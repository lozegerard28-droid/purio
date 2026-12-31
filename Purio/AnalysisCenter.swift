//
//  AnalysisCenter.swift
//  Purio
//
//  Analyse automatique : doublons exacts, photos floues puis photos
//  similaires. Les mesures par photo (netteté + empreinte perceptuelle) sont
//  enregistrées dans AnalysisCacheStore : au lancement suivant, seul le
//  manque est calculé. L'initialisation de démarrage est pilotée par
//  StartupCoordinator (barre de progression de l'écran de démarrage) ; les
//  changements de photothèque ensuite sont traités de façon incrémentale en
//  arrière-plan.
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
    /// true quand une passe complète a produit tous les résultats (démarrage ou arrière-plan).
    private(set) var isInitialized = false

    private let queue = DispatchQueue(label: "com.anonymousdev-1.purio.analysis", qos: .userInitiated)
    private var currentFlag: CancelFlag?
    private var lastSignature: Int?
    private var lastProgressPost: TimeInterval = 0
    private var startupRunning = false

    private init() {
        NotificationCenter.default.addObserver(forName: .libraryDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.restartIfNeeded()
        }
    }

    // MARK: - Initialisation de démarrage (écran de démarrage)

    /// Passe complète de démarrage : cache, doublons, mesures des photos, floues, similaires.
    /// `progress` : 0 à 1 sur la partie analyse ; `stage` : libellé localisé de l'étape.
    /// `completion` est appelé sur le thread principal quand tout est prêt.
    func runInitialization(progress: @escaping (Double, String) -> Void, completion: @escaping () -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else {
            DispatchQueue.main.async(execute: completion)
            return
        }
        let items = PhotoLibraryService.shared.items
        let signature = Self.signature(for: items)
        if lastSignature == signature, duplicateGroups != nil, blurryItems != nil, similarGroups != nil {
            progress(1, L("Prêt"))
            completion()
            return
        }

        let flag = CancelFlag()
        currentFlag?.cancel()
        currentFlag = flag
        lastSignature = signature
        startupRunning = true

        duplicateGroups = nil
        similarGroups = nil
        blurryItems = nil
        blurryProgress = 0
        similarProgress = 0
        isRunningDuplicates = true
        isRunningBlurry = true
        isRunningSimilar = true
        post()

        queue.async { [weak self] in
            guard let self = self, !flag.isCancelled else { return }
            self.process(items: items, flag: flag, startup: true, progress: progress, completion: completion)
        }
    }

    // MARK: - Démarrage / rafraîchissement en arrière-plan

    /// Démarre l'analyse si nécessaire (lancement, retour au premier plan,
    /// chargement de la photothèque). Ne relance rien si les résultats sont
    /// déjà prêts pour la même photothèque ou si un travail est en cours.
    func startIfNeeded() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else { return }
        // Une initialisation de démarrage est en cours : c'est elle qui pilote tout.
        if StartupCoordinator.shared.isStarted && !StartupCoordinator.shared.isFinished && !startupRunning { return }
        let items = PhotoLibraryService.shared.items
        let signature = Self.signature(for: items)
        if lastSignature == signature, duplicateGroups != nil, blurryItems != nil, similarGroups != nil {
            return
        }
        let running = currentFlag != nil && (startupRunning || isRunningDuplicates || isRunningBlurry || isRunningSimilar)
        if running && lastSignature == signature { return }
        beginBackground(items: items, signature: signature)
    }

    /// Relance l'analyse pour la photothèque courante (après un changement).
    func restartIfNeeded() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else { return }
        if StartupCoordinator.shared.isStarted && !StartupCoordinator.shared.isFinished && !startupRunning { return }
        let items = PhotoLibraryService.shared.items
        let signature = Self.signature(for: items)
        let hasResults = duplicateGroups != nil && blurryItems != nil && similarGroups != nil
        let running = currentFlag != nil && (startupRunning || isRunningDuplicates || isRunningBlurry || isRunningSimilar)
        if lastSignature == signature, hasResults || running { return }
        beginBackground(items: items, signature: signature)
    }

    private func beginBackground(items: [MediaItem], signature: Int) {
        let flag = CancelFlag()
        currentFlag?.cancel()
        currentFlag = flag
        lastSignature = signature
        startupRunning = false

        duplicateGroups = nil
        similarGroups = nil
        blurryItems = nil
        blurryProgress = 0
        similarProgress = 0
        isRunningDuplicates = true
        isRunningBlurry = true
        isRunningSimilar = true
        post()

        queue.async { [weak self] in
            guard let self = self, !flag.isCancelled else { return }
            self.process(items: items, flag: flag, startup: false, progress: { _, _ in }, completion: nil)
        }
    }

    // MARK: - Moteur incrémental

    /// Poids internes de la passe (0 à 1) : cache, doublons, mesures, floues, similaires, finalisation.
    private func process(items: [MediaItem], flag: CancelFlag, startup: Bool,
                         progress: @escaping (Double, String) -> Void, completion: (() -> Void)?) {
        var lastEmit: CFTimeInterval = 0
        func emit(_ value: Double, _ stage: String, force: Bool = false) {
            guard startup else { return }
            let now = CACurrentMediaTime()
            if !force && now - lastEmit < 0.08 && value < 0.999 { return }
            lastEmit = now
            let clamped = min(max(value, 0), 1)
            DispatchQueue.main.async {
                progress(clamped, stage)
            }
        }

        let cache = AnalysisCacheStore.shared

        // 1. Cache persistant : lecture + retrait des éléments disparus de la photothèque.
        emit(0.01, L("Lecture du cache…"), force: true)
        var metrics = cache.load()
        let existingIDs = Set(items.map { $0.id })
        var kept: [String: AnalysisMetric] = [:]
        kept.reserveCapacity(items.count)
        for (id, metric) in metrics where existingIDs.contains(id) {
            kept[id] = metric
        }
        cache.replaceAll(kept)
        metrics = kept
        if flag.isCancelled { cache.save(); return }

        // 2. Doublons exacts (très rapide, sur les métadonnées).
        emit(0.08, L("Analyse des doublons…"), force: true)
        let duplicates = PhotoAnalyzer.duplicates(in: items)
        DispatchQueue.main.async {
            guard self.currentFlag === flag else { return }
            self.duplicateGroups = duplicates
            self.isRunningDuplicates = false
            self.post()
        }
        if flag.isCancelled { cache.save(); return }

        // 3. Mesures des photos (une seule vignette par photo, réutilisée si déjà en cache).
        emit(0.14, L("Analyse des photos…"), force: true)
        let photos = items.filter { !$0.isVideo && !$0.isScreenshot }
        var hashesByID: [String: UInt64] = [:]
        var sharpnessByID: [String: Double] = [:]
        var toCompute: [MediaItem] = []
        var finished = 0
        for item in photos {
            let fingerprint = item.analysisFingerprint
            if let entry = metrics[item.id], entry.done, entry.fingerprint == fingerprint {
                finished += 1
                if let hex = entry.dhash, let value = UInt64(hex, radix: 16) {
                    hashesByID[item.id] = value
                }
                if let blur = entry.blur {
                    sharpnessByID[item.id] = blur
                }
            } else {
                toCompute.append(item)
            }
        }
        let total = max(photos.count, 1)
        var lastCacheSave = Date()
        if !toCompute.isEmpty {
            for (index, item) in toCompute.enumerated() {
                if flag.isCancelled { cache.save(); return }
                let result = PhotoAnalyzer.metrics(for: item.id)
                let entry = AnalysisMetric(fingerprint: item.analysisFingerprint,
                                           blur: result.sharpness,
                                           dhash: result.dHash.map { String($0, radix: 16) },
                                           done: true)
                cache.set(entry, for: item.id)
                if let sharp = result.sharpness { sharpnessByID[item.id] = sharp }
                if let hash = result.dHash { hashesByID[item.id] = hash }
                finished += 1
                emit(0.14 + 0.72 * Double(finished) / Double(total), L("Analyse des photos…"))
                if index % 20 == 19, Date().timeIntervalSince(lastCacheSave) > 1.0 {
                    // Sauvegarde partielle : une interruption (app quittée, « Passer »)
                    // ne fait perdre que les dernières photos analysées.
                    cache.save()
                    lastCacheSave = Date()
                    DispatchQueue.main.async {
                        guard self.currentFlag === flag, !flag.isCancelled else { return }
                        self.blurryProgress = 0.5 * Double(finished) / Double(total)
                        self.similarProgress = 0.5 * Double(finished) / Double(total)
                        self.post()
                    }
                }
            }
        }
        if flag.isCancelled { cache.save(); return }

        // 4. Photos floues (reconstruction instantanée depuis les scores).
        emit(0.86, L("Analyse des photos floues…"), force: true)
        let blurry = PhotoAnalyzer.blurryItems(from: items, scores: sharpnessByID)
        if flag.isCancelled { cache.save(); return }

        // 5. Photos similaires (regroupement instantané depuis les empreintes).
        emit(0.90, L("Analyse des photos similaires…"), force: true)
        let similar = PhotoAnalyzer.similarGroups(from: items, hashes: hashesByID)
        if flag.isCancelled { cache.save(); return }

        // 6. Finalisation : enregistrement du cache et publication des résultats.
        emit(0.97, L("Finalisation…"), force: true)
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
            self.startupRunning = false
            self.isInitialized = true
            self.post()
            completion?()
        }
        emit(1.0, L("Finalisation…"), force: true)
    }

    // MARK: - Signature de la photothèque

    private static func signature(for items: [MediaItem]) -> Int {
        var hasher = Hasher()
        hasher.combine(items.count)
        hasher.combine(items.first?.id)
        hasher.combine(items.last?.id)
        if items.count > 2 {
            hasher.combine(items[items.count / 2].id)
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
            let ids = Set(items.map { $0.id })
            return PhotoAnalyzer.Group(items: items, preselectedIDs: group.preselectedIDs.intersection(ids))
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
        case .blurry: return blurryProgress
        case .similar: return similarProgress
        }
    }
}
