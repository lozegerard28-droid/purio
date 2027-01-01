//
//  AnalysisCenter.swift
//  Purio
//
//  Analyse automatique en arrière-plan PENDANT que l'app tourne : doublons
//  exacts, photos floues puis photos similaires. Le démarrage (écran du logo)
//  ne fait que vérifier la photothèque et comparer à l'état enregistré ; ici,
//  seules les photos nouvelles ou modifiées sont mesurées (cache persistant
//  par photo), les résultats sont conservés dans AnalysisCacheStore et l'état
//  est enregistré régulièrement pour reprendre où on en était.
//

import Foundation
import UIKit

extension Notification.Name {
    /// Émis quand une analyse progresse ou se termine.
    static let analysisDidUpdate = Notification.Name("purio.analysisDidUpdate")
}

final class AnalysisCenter {

    static let shared = AnalysisCenter()

    enum Kind {
        case duplicates
        case similar
        case blurry
    }

    /// Drapeau d'annulation sûr entre threads (une nouvelle analyse annule l'ancienne).
    private final class CancelFlag {
        private let lock = NSLock()
        private var cancelled = false
        func cancel() {
            lock.lock()
            cancelled = true
            lock.unlock()
        }
        var isCancelled: Bool {
            lock.lock()
            defer { lock.unlock() }
            return cancelled
        }
    }

    // MARK: - Résultats (toujours lus sur le thread principal)

    private(set) var duplicateGroups: [PhotoAnalyzer.Group]?
    private(set) var similarGroups: [PhotoAnalyzer.Group]?
    private(set) var blurryItems: [MediaItem]?

    private(set) var isRunningDuplicates = false
    private(set) var isRunningBlurry = false
    private(set) var isRunningSimilar = false
    private(set) var blurryProgress: Double = 0
    private(set) var similarProgress: Double = 0
    /// true quand une passe complète a produit tous les résultats.
    private(set) var isInitialized = false

    private let queue = DispatchQueue(label: "com.anonymousdev-1.purio.analysis", qos: .utility)
    private var currentFlag: CancelFlag?
    private var lastSignature: Int?
    private var lastProgressPost: TimeInterval = 0

    private init() {
        NotificationCenter.default.addObserver(forName: .libraryDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.restartIfNeeded()
        }
    }

    // MARK: - Démarrage / rafraîchissement en arrière-plan

    /// Démarre l'analyse si nécessaire (après l'écran de démarrage, retour au
    /// premier plan, chargement de la photothèque). Ne relance rien si les
    /// résultats sont déjà prêts pour la même photothèque ou si un travail est
    /// déjà en cours pour cette même photothèque.
    func startIfNeeded() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else { return }
        // Pendant la vérification de démarrage, c'est elle qui pilote ; l'analyse
        // démarre dès qu'elle est terminée (l'app est révélée).
        if StartupCoordinator.shared.isStarted && !StartupCoordinator.shared.isFinished { return }
        let items = PhotoLibraryService.shared.items
        let signature = Self.signature(for: items)
        if lastSignature == signature, duplicateGroups != nil, blurryItems != nil, similarGroups != nil {
            return
        }
        let running = currentFlag != nil && (isRunningDuplicates || isRunningBlurry || isRunningSimilar)
        if running && lastSignature == signature { return }
        beginBackground(items: items, signature: signature)
    }

    /// Relance l'analyse pour la photothèque courante (après un changement).
    func restartIfNeeded() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else { return }
        if StartupCoordinator.shared.isStarted && !StartupCoordinator.shared.isFinished { return }
        let items = PhotoLibraryService.shared.items
        let signature = Self.signature(for: items)
        let hasResults = duplicateGroups != nil && blurryItems != nil && similarGroups != nil
        let running = currentFlag != nil && (isRunningDuplicates || isRunningBlurry || isRunningSimilar)
        if lastSignature == signature, hasResults || running { return }
        beginBackground(items: items, signature: signature)
    }

    private func beginBackground(items: [MediaItem], signature: Int) {
        // Instantané des tailles pris sur le thread principal (source de vérité).
        let sizes = PhotoLibraryService.shared.assetSizeCache
        let flag = CancelFlag()
        currentFlag?.cancel()
        currentFlag = flag
        lastSignature = signature

        duplicateGroups = nil
        similarGroups = nil
        blurryItems = nil
        blurryProgress = 0
        similarProgress = 0
        isInitialized = false
        isRunningDuplicates = true
        isRunningBlurry = true
        isRunningSimilar = true
        post()

        queue.async { [weak self] in
            guard let self = self, !flag.isCancelled else { return }
            // À chaque démarrage d'analyse (lancement, ajout/suppression de photos),
            // l'état est enregistré hors du thread principal pour le prochain lancement.
            LibraryStateStore.shared.save(items: items, sizes: sizes)
            self.process(items: items, flag: flag)
        }
    }

    // MARK: - Moteur incrémental (arrière-plan)

    /// Poids internes : cache, doublons, mesures des photos, floues, similaires, finalisation.
    private func process(items: [MediaItem], flag: CancelFlag) {
        let cache = AnalysisCacheStore.shared

        // 1. Cache persistant : lecture + retrait des éléments disparus de la photothèque.
        var metrics = cache.load()
        let existingIDs = Set(items.map { $0.id })
        let kept = metrics.filter { existingIDs.contains($0.key) }
        if kept.count != metrics.count {
            cache.replaceAll(kept)
            metrics = kept
        }
        if flag.isCancelled { cache.save(); return }

        // 2. Doublons de vidéos par métadonnées fiables (très rapide).
        let metadataDuplicates = PhotoAnalyzer.exactDuplicatesByMetadata(in: items)
        DispatchQueue.main.async {
            guard self.currentFlag === flag else { return }
            self.duplicateGroups = metadataDuplicates
            self.isRunningDuplicates = false
            self.post()
        }
        if flag.isCancelled { cache.save(); return }

        // 3. Mesures des photos (une seule vignette par photo, réutilisée si déjà
        // en cache). Les captures sont mesurées aussi : leur empreinte
        // perceptuelle et leur miniature servent aux doublons par ressemblance.
        let photos = items.filter { !$0.isVideo }
        var hashesByID: [String: UInt64] = [:]
        var sharpnessByID: [String: Double] = [:]
        var thumbsByID: [String: Data] = [:]
        var toCompute: [MediaItem] = []
        var finished = 0
        for item in photos {
            let fingerprint = item.analysisFingerprint
            if let entry = metrics[item.id], entry.done, entry.fingerprint == fingerprint,
               (entry.version ?? 1) >= PhotoAnalyzer.metricsVersion {
                finished += 1
                if let hex = entry.dhash, let value = UInt64(hex, radix: 16) {
                    hashesByID[item.id] = value
                }
                if let blur = entry.blur {
                    sharpnessByID[item.id] = blur
                }
                if let encoded = entry.thumb, let data = Data(base64Encoded: encoded) {
                    thumbsByID[item.id] = data
                }
            } else {
                toCompute.append(item)
            }
        }
        let total = max(photos.count, 1)
        var lastCacheSave = Date()
        var lastUIProgress: CFTimeInterval = 0
        if !toCompute.isEmpty {
            for (index, item) in toCompute.enumerated() {
                if flag.isCancelled { cache.save(); return }
                let result = PhotoAnalyzer.metrics(for: item.id)
                // Une photo iCloud indisponible (ou une erreur de lecture) ne doit pas
                // être marquée comme analysée : elle sera réessayée (prochain lancement
                // ou prochaine passe) au lieu de rester exclue pour toujours.
                let hasData = result.sharpness != nil || result.dHash != nil || result.thumb != nil
                if hasData {
                    let entry = AnalysisMetric(fingerprint: item.analysisFingerprint,
                                               blur: result.sharpness,
                                               dhash: result.dHash.map { String($0, radix: 16) },
                                               done: true,
                                               content: result.content,
                                               thumb: result.thumb?.base64EncodedString(),
                                               version: PhotoAnalyzer.metricsVersion)
                    cache.set(entry, for: item.id)
                }
                if let sharp = result.sharpness { sharpnessByID[item.id] = sharp }
                if let hash = result.dHash { hashesByID[item.id] = hash }
                if let thumb = result.thumb { thumbsByID[item.id] = thumb }
                finished += 1

                // Progression discrète (throttlée) pour les écrans d'attente.
                let fraction = Double(finished) / Double(total)
                let now = CACurrentMediaTime()
                if now - lastUIProgress > 0.15 {
                    lastUIProgress = now
                    DispatchQueue.main.async {
                        guard self.currentFlag === flag, !flag.isCancelled else { return }
                        self.blurryProgress = 0.5 * fraction
                        self.similarProgress = 0.5 * fraction
                        self.post()
                    }
                }

                // Sauvegarde partielle régulière : une interruption (app quittée,
                // arrière-plan) ne fait perdre que les dernières photos analysées.
                if index % 20 == 19, Date().timeIntervalSince(lastCacheSave) > 1.0 {
                    cache.save()
                    lastCacheSave = Date()
                }
            }
        }
        if flag.isCancelled { cache.save(); return }

        // 3 bis. Doublons de photos par ressemblance des images : le poids du
        // fichier n'est jamais utilisé, deux photos différentes de même poids
        // ne sont donc jamais regroupées.
        let photoDuplicates = PhotoAnalyzer.exactPhotoDuplicates(in: items, hashes: hashesByID, thumbs: thumbsByID)
        let merged = (metadataDuplicates + photoDuplicates).sorted { $0.totalBytes > $1.totalBytes }
        DispatchQueue.main.async {
            guard self.currentFlag === flag else { return }
            self.duplicateGroups = merged
            self.post()
        }
        if flag.isCancelled { cache.save(); return }

        // 4. Photos floues (reconstruction instantanée depuis les scores).
        let blurry = PhotoAnalyzer.blurryItems(from: items, scores: sharpnessByID)
        if flag.isCancelled { cache.save(); return }

        // 5. Photos similaires (regroupement instantané depuis les empreintes).
        let similar = PhotoAnalyzer.similarGroups(from: items, hashes: hashesByID)
        if flag.isCancelled { cache.save(); return }

        // 6. Finalisation : enregistrement du cache et publication des résultats.
        cache.saveNow()
        if flag.isCancelled { return }

        DispatchQueue.main.async {
            guard self.currentFlag === flag else { return }
            self.blurryItems = blurry
            self.blurryProgress = 1
            self.isRunningBlurry = false
            self.similarGroups = similar
            self.similarProgress = 1
            self.isRunningSimilar = false
            self.isInitialized = true
            self.post()
        }
    }

    // MARK: - Signature de la photothèque

    /// Signature complète (identifiants + empreintes) : toute photo ajoutée,
    /// supprimée ou modifiée change la signature et déclenche une passe incrémentale.
    private static func signature(for items: [MediaItem]) -> Int {
        var hasher = Hasher()
        hasher.combine(items.count)
        for item in items {
            hasher.combine(item.id)
            hasher.combine(item.analysisFingerprint)
        }
        return hasher.finalize()
    }

    private func post() {
        lastProgressPost = Date().timeIntervalSince1970
        NotificationCenter.default.post(name: .analysisDidUpdate, object: nil)
    }

    // MARK: - Lecture filtrée (listes gardées / à supprimer exclues)

    static func filterGroups(_ groups: [PhotoAnalyzer.Group]) -> [PhotoAnalyzer.Group] {
        let store = LibraryStore.shared
        return groups.compactMap { group in
            let items = group.items.filter { !store.isExcluded($0.id) }
            guard items.count > 1 else { return nil }
            // L'ordre du groupe est conservé (meilleure photo en tête) : la sélection
            // suggérée est reconstruite sur les éléments restants (tous sauf le premier).
            // Ainsi, si la meilleure photo a été gardée, la meilleure restante n'est
            // jamais présélectionnée à supprimer.
            return PhotoAnalyzer.Group(items: items, preselectedIDs: Set(items.dropFirst().map { $0.id }))
        }
    }

    /// Doublons prêts (filtrés), ou nil si l'analyse n'est pas encore terminée.
    func filteredDuplicates() -> [PhotoAnalyzer.Group]? {
        guard let groups = duplicateGroups else { return nil }
        return Self.filterGroups(groups)
    }

    /// Photos similaires prêtes (filtrées), ou nil si l'analyse n'est pas encore terminée.
    func filteredSimilar() -> [PhotoAnalyzer.Group]? {
        guard let groups = similarGroups else { return nil }
        return Self.filterGroups(groups)
    }

    /// Photos floues prêtes (filtrées), ou nil si l'analyse n'est pas encore terminée.
    func filteredBlurry() -> [MediaItem]? {
        guard let items = blurryItems else { return nil }
        let store = LibraryStore.shared
        return items.filter { !store.isExcluded($0.id) }
    }

    /// L'analyse demandée est-elle terminée ?
    func isReady(_ kind: Kind) -> Bool {
        switch kind {
        case .duplicates: return filteredDuplicates() != nil
        case .similar: return filteredSimilar() != nil
        case .blurry: return filteredBlurry() != nil
        }
    }

    /// Progression (0 à 1) de l'analyse demandée.
    func progress(for kind: Kind) -> Double {
        switch kind {
        case .duplicates: return isReady(.duplicates) ? 1 : 0.15
        case .blurry: return isRunningBlurry ? max(0.06, blurryProgress) : (isReady(.blurry) ? 1 : 0.06)
        case .similar: return isRunningSimilar ? max(0.06, similarProgress) : (isReady(.similar) ? 1 : 0.06)
        }
    }
}
