//
//  StartupCoordinator.swift
//  Purio
//
//  Orchestre l'initialisation de démarrage pendant l'écran du logo :
//  1. chargement de la photothèque (métadonnées et poids),
//  2. lecture du cache d'analyse persistant,
//  3. doublons exacts,
//  4. mesures des photos (netteté + empreinte, uniquement ce qui manque),
//  5. photos floues et photos similaires,
//  6. finalisation (enregistrement du cache).
//  La progression (0 à 1) et l'étape affichée reflètent le travail réel.
//

import UIKit

final class StartupCoordinator {

    static let shared = StartupCoordinator()

    private(set) var progress: Double = 0
    private(set) var stage: String = L("Préparation…")
    private(set) var isStarted = false
    private(set) var isFinished = false

    /// Appelé sur le thread principal à chaque avancement (progression, étape).
    var onUpdate: ((Double, String) -> Void)?
    /// Appelé sur le thread principal quand toute l'initialisation est terminée.
    var onFinish: (() -> Void)?

    private init() {}

    // MARK: - Démarrage

    func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !isStarted else { return }
        isStarted = true
        report(0.01, L("Préparation…"))

        let library = PhotoLibraryService.shared
        // Sans accès aux photos (onboarding, accès refusé), il n'y a rien à initialiser.
        guard library.hasAnyAccess else {
            report(1, L("Prêt"))
            finish()
            return
        }

        if library.isLoaded && !library.isLoading {
            beginAnalysis()
            return
        }

        library.loadingProgressHandler = { [weak self] value in
            self?.report(0.01 + 0.07 * min(max(value, 0), 1), L("Préparation…"))
        }
        library.refresh { [weak self] in
            PhotoLibraryService.shared.loadingProgressHandler = nil
            self?.beginAnalysis()
        }
    }

    private func beginAnalysis() {
        report(0.08, L("Lecture du cache…"))
        AnalysisCenter.shared.runInitialization(progress: { [weak self] value, stage in
            self?.report(0.08 + 0.92 * min(max(value, 0), 1), stage)
        }, completion: { [weak self] in
            self?.report(1, L("Prêt"))
            self?.finish()
        })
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

    /// L'utilisateur choisit de ne pas attendre : l'écran de démarrage se ferme
    /// et le travail en cours continue en arrière-plan (cache partiel, puis
    /// analyse complète qui met l'app à jour via .analysisDidUpdate).
    func skip() {
        dispatchPrecondition(condition: .onQueue(.main))
        // Rien à annuler : le travail reste sur sa file et se terminera.
    }
}
