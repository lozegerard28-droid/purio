//
//  AnalysisCenter.swift
//  Purio
//
//  Analyse automatique en arrière-plan dès le lancement : doublons exacts,
//  photos floues puis photos similaires. Les résultats sont mis en cache et
//  partagés entre l'Accueil, la grille et le balayage pour que tout soit
//  immédiat à l'ouverture d'un outil.
//

import Foundation
import UIKit

extension Notification.Name {
    /// Émis quand une analyse en arrière-plan progresse ou se termine.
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

    private let queue = DispatchQueue(label: "com.anonymousdev-1.purio.analysis", qos: .utility)
    private var currentFlag: CancelFlag?
    private var lastSignature: Int?
    private var lastProgressPost: TimeInterval = 0

    private init() {
        NotificationCenter.default.addObserver(forName: .libraryDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.restartIfNeeded()
        }
    }

    // MARK: - Démarrage

    /// Démarre l'analyse si nécessaire (lancement, retour au premier plan,
    /// chargement de la photothèque). Ne relance rien si les résultats sont
    /// déjà prêts pour la même photothèque.
    func startIfNeeded() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else { return }
        let items = PhotoLibraryService.shared.items
        let signature = Self.signature(for: items)
        if lastSignature == signature, duplicateGroups != nil, blurryItems != nil, similarGroups != nil {
            return
        }
        lastSignature = signature
        let flag = CancelFlag()
        currentFlag?.cancel()
        currentFlag = flag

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
            // 1. Doublons exacts (très rapide).
            let duplicates = PhotoAnalyzer.duplicates(in: items)
            DispatchQueue.main.async {
                guard self.currentFlag === flag else { return }
                self.duplicateGroups = duplicates
                self.isRunningDuplicates = false
                self.post()
            }

            // 2. Photos floues (variance du laplacien).
            if flag.isCancelled { return }
            let blurry = PhotoAnalyzer.blurry(in: items, progress: { value in
                self.report(progress: value, flag: flag, kind: .blurry)
            }, isCancelled: { flag.isCancelled })
            DispatchQueue.main.async {
                guard self.currentFlag === flag else { return }
                self.blurryItems = flag.isCancelled ? nil : blurry
                self.blurryProgress = 1
                self.isRunningBlurry = flag.isCancelled
                self.post()
            }

            // 3. Photos similaires (empreinte perceptuelle, le plus long).
            if flag.isCancelled { return }
            let similar = PhotoAnalyzer.similar(in: items, progress: { value in
                self.report(progress: value, flag: flag, kind: .similar)
            }, isCancelled: { flag.isCancelled })
            DispatchQueue.main.async {
                guard self.currentFlag === flag else { return }
                self.similarGroups = flag.isCancelled ? nil : similar
                self.similarProgress = 1
                self.isRunningSimilar = flag.isCancelled
                self.post()
            }
        }
    }

    /// Relance l'analyse pour la photothèque courante (après un chargement).
    func restartIfNeeded() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard PhotoLibraryService.shared.isLoaded else { return }
        let signature = Self.signature(for: PhotoLibraryService.shared.items)
        let hasResults = duplicateGroups != nil && blurryItems != nil && similarGroups != nil
        let running = currentFlag != nil && (isRunningDuplicates || isRunningBlurry || isRunningSimilar)
        if lastSignature == signature, hasResults || running { return }
        startIfNeeded()
    }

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

    private func report(progress: Double, flag: CancelFlag, kind: Kind) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.currentFlag === flag else { return }
            switch kind {
            case .blurry: self.blurryProgress = progress
            case .similar: self.similarProgress = progress
            case .duplicates: break
            }
            let now = Date().timeIntervalSince1970
            if now - self.lastProgressPost >= 0.25 || progress >= 1 {
                self.lastProgressPost = now
                self.post()
            }
        }
    }

    private func post() {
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

    /// Photos similaires prêtes (filtrées), ou nil si l'analyse n'est pas terminée.
    func filteredSimilar() -> [PhotoAnalyzer.Group]? {
        guard let groups = similarGroups else { return nil }
        return Self.filterGroups(groups)
    }

    /// Photos floues prêtes (filtrées), ou nil si l'analyse n'est pas terminée.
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
