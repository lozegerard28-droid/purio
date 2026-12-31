//
//  StartupCoordinator.swift
//  Purio
//
//  Initialisation de démarrage pendant l'écran du logo : elle ne fait AUCUNE
//  analyse d'image. Elle vérifie simplement la photothèque (métadonnées),
//  la compare à l'état enregistré au lancement précédent (photos ajoutées,
//  supprimées, modifiées), nettoie le cache des photos disparues et enregistre
//  le nouvel état. Les doublons, photos floues et photos similaires sont
//  analysés ensuite pendant que l'app tourne, en arrière-plan (AnalysisCenter).
//

import UIKit

final class StartupCoordinator {

    static let shared = StartupCoordinator()

    private(set) var progress: Double = 0
    private(set) var stage: String = L("Préparation…")
    private(set) var isStarted = false
    private(set) var isFinished = false
    /// Résultat de la comparaison avec le lancement précédent (diagnostic / tests).
    private(set) var lastDiff: LibraryDiff?

    /// Appelé sur le thread principal à chaque avancement (progression, étape).
    var onUpdate: ((Double, String) -> Void)?
    /// Appelé sur le thread principal quand la vérification de démarrage est terminée.
    var onFinish: (() -> Void)?

    private let queue = DispatchQueue(label: "com.anonymousdev-1.purio.startup", qos: .userInitiated)

    private init() {}

    // MARK: - Démarrage

    func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !isStarted else { return }
        isStarted = true
        report(0.02, L("Préparation…"))

        let library = PhotoLibraryService.shared
        // Sans accès aux photos (onboarding, accès refusé), il n'y a rien à vérifier.
        guard library.hasAnyAccess else {
            report(1, L("Prêt"))
            finish()
            return
        }

        if library.isLoaded && !library.isLoading {
            beginCompare()
            return
        }

        report(0.04, L("Vérification de la photothèque…"))
        library.loadingProgressHandler = { [weak self] value in
            let mapped = 0.04 + 0.46 * min(max(value, 0), 1)
            self?.report(mapped, L("Vérification de la photothèque…"))
        }
        library.refresh { [weak self] in
            PhotoLibraryService.shared.loadingProgressHandler = nil
            self?.beginCompare()
        }
    }

    /// Compare la photothèque à l'état enregistré, nettoie le cache des photos
    /// disparues et enregistre le nouvel état (aucune analyse d'image).
    private func beginCompare() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !isFinished else { return }
        report(0.58, L("Comparaison avec le dernier état…"))
        let items = PhotoLibraryService.shared.items

        queue.async { [weak self] in
            guard let self = self else { return }
            let store = LibraryStateStore.shared
            let diff = store.diff(items: items)

            // Les mesures des photos disparues ne servent plus : on les retire du cache.
            // Les photos modifiées ont une empreinte différente : elles seront recalculées.
            let existingIDs = Set(items.map { $0.id })
            AnalysisCacheStore.shared.prune(existingIDs: existingIDs, removedIDs: diff.removedIDs)

            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.lastDiff = diff
                self.report(0.84, L("Enregistrement de l'état…"))
                self.queue.async { [weak self] in
                    guard let self = self else { return }
                    store.saveNow(items: items)
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        self.report(1, L("Prêt"))
                        self.finish()
                    }
                }
            }
        }
    }

    private func report(_ value: Double, _ stage: String) {
        progress = min(max(value, 0), 1)
        self.stage = stage
        onUpdate?(progress, stage)
    }

    private func finish() {
        guard !isFinished else { return }
        isFinished = true
        onFinish?()
    }
}
