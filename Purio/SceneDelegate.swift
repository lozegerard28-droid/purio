//
//  SceneDelegate.swift
//  Purio
//
//  Démarrage : animation du logo qui zoome en révélant l'app (uniquement au
//  lancement à froid), puis page « Aujourd'hui, avant » si le tri du jour n'a
//  pas encore été fait aujourd'hui.
//

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    private var didShowLaunchExperience = false
    private var didFinishLaunchFlow = false
    private var pendingOpenDailyTriage = false
    /// Jour pour lequel le tri du jour a déjà été proposé (permet de le reproposer
    /// le lendemain si l'app reste ouverte en arrière-plan).
    private var triagePresentedForDay: String?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        // « Quoi de neuf » : une installation neuve prend le build courant comme
        // référence sans rien afficher ; une mise à jour montrera ses nouveautés.
        WhatsNew.registerLaunch()

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = AppRouter.makeRoot()
        self.window = window
        window.makeKeyAndVisible()

        ThemeManager.shared.apply()

        NotificationCenter.default.addObserver(self, selector: #selector(handleLanguageChange),
                                               name: .didChangeLanguage, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleOpenDailyTriage),
                                               name: .openDailyTriageRequested, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleDailyTriageChange),
                                               name: .dailyTriageDidChange, object: nil)

        // Le rappel quotidien est toujours recalé sur les réglages actuels.
        DailyReminderManager.shared.syncSchedule()

        // Vérification de démarrage pendant l'écran du logo : la photothèque est
        // comparée à l'état enregistré au lancement précédent (ajouts, suppressions,
        // modifications), sans aucune analyse d'image. Les doublons, photos floues
        // et photos similaires sont analysés ensuite pendant que l'app tourne.
        if !didShowLaunchExperience {
            didShowLaunchExperience = true
            let coordinator = StartupCoordinator.shared
            let splash = LaunchSplashView.present(in: window) { [weak self] in
                guard let self = self else { return }
                self.didFinishLaunchFlow = true
                if self.pendingOpenDailyTriage {
                    self.pendingOpenDailyTriage = false
                    self.presentDailyTriageIfNeeded(force: true)
                } else {
                    self.presentDailyTriageIfNeeded()
                }
                // « Quoi de neuf » après une mise à jour : passe après le tuto
                // et le tri du jour s'ils sont affichés (sinon il attend).
                self.presentWhatsNewIfNeeded()
                AnalysisCenter.shared.startIfNeeded()
            }
            coordinator.onUpdate = { [weak splash] progress, stage in
                splash?.setProgress(progress, stage: stage)
            }
            coordinator.onFinish = { [weak splash] in
                splash?.completeInitialization()
            }
            if coordinator.isStarted {
                splash.setProgress(coordinator.progress, stage: coordinator.stage)
                if coordinator.isFinished { splash.completeInitialization() }
            } else {
                coordinator.start()
            }
        }
    }

    func sceneDidDisconnect(_ scene: UIScene) {}

    func sceneDidBecomeActive(_ scene: UIScene) {
        refreshLibraryIfNeeded()
    }

    func sceneWillResignActive(_ scene: UIScene) {}

    func sceneWillEnterForeground(_ scene: UIScene) {
        refreshRootIfNeeded()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Enregistre l'état de la photothèque à la mise en arrière-plan pour que
        // le prochain démarrage n'ait qu'à comparer. La construction de l'instantané
        // se fait sur la file d'écriture (jamais sur le thread principal).
        let service = PhotoLibraryService.shared
        if service.isLoaded {
            LibraryStateStore.shared.save(items: service.items, sizes: service.assetSizeCache)
        }
    }

    // MARK: - Événements

    @objc private func handleLanguageChange() {
        // Le rappel quotidien est régénéré dans la nouvelle langue.
        DailyReminderManager.shared.syncSchedule()
        AppRouter.setRoot(AppRouter.makeRoot(), animated: true)
        // Nouveautés en attente : réessayer dans la nouvelle langue.
        presentWhatsNewIfNeeded(after: 0.6)
    }

    /// Le tri du jour vient de se terminer (ou d'être passé) : « Quoi de neuf »
    /// peut alors s'afficher s'il reste des nouveautés à montrer.
    @objc private func handleDailyTriageChange() {
        presentWhatsNewIfNeeded(after: 0.8)
    }

    /// L'utilisateur a touché la notification de rappel : ouvre le tri du jour.
    @objc private func handleOpenDailyTriage() {
        if didFinishLaunchFlow {
            presentDailyTriageIfNeeded(force: true)
        } else {
            pendingOpenDailyTriage = true
        }
    }

    @objc private func handleAppSettingsChange() {
        // Le mode de thème applique déjà ThemeManager.apply() lui-même. Pour les
        // couleurs, on rafraîchit seulement les teintes : réécrire le style de
        // fenêtre pendant le sélecteur de couleur bloquait l'app (V1.7.0).
        AppRouter.refreshWindowAppearance()
    }

    @objc private func handleBecomeActive() {
        refreshRootIfNeeded()
        refreshLibraryIfNeeded()
        // Au retour au premier plan : propose le tri du jour s'il n'est pas encore
        // fait aujourd'hui (nouveau jour, rappel ouvert, etc.).
        if didFinishLaunchFlow {
            presentDailyTriageIfNeeded()
        }
        presentWhatsNewIfNeeded()
        AnalysisCenter.shared.startIfNeeded()
    }

    // MARK: - Quoi de neuf

    /// Présente les nouveautés en attente une seule fois, quand l'écran principal
    /// est visible et qu'aucun autre écran (tutoriel, tri du jour, feuille) n'est
    /// affiché. Réessaie un peu plus tard sans perdre l'état « à voir ».
    private func presentWhatsNewIfNeeded(after delay: TimeInterval = 0, retries: Int = 0) {
        guard didFinishLaunchFlow, !WhatsNew.pendingReleases.isEmpty else { return }
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.presentWhatsNewIfNeeded(retries: retries)
            }
            return
        }
        guard AppSettings.shared.hasCompletedOnboarding else { return }
        let retry: () -> Void = { [weak self] in
            // Réessaie tant que l'écran principal est occupé (tutoriel, tri du
            // jour, transition…) sans jamais marquer les nouveautés comme vues.
            guard let self = self, retries < 120 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                self?.presentWhatsNewIfNeeded(retries: retries + 1)
            }
        }
        guard let window = window, let root = window.rootViewController as? TabBarController,
              root.presentedViewController == nil else {
            retry()
            return
        }
        WhatsNew.presentIfNeeded(from: root)
    }

    // MARK: - Tri du jour au démarrage

    /// Affiche la page « Aujourd'hui, avant » au démarrage ou au retour au premier
    /// plan si le tri du jour n'a pas été fait aujourd'hui. Ne fait rien sinon.
    /// `force` = ouvert depuis la notification (même si déjà fait aujourd'hui).
    private func presentDailyTriageIfNeeded(force: Bool = false) {
        if !force {
            guard triagePresentedForDay != AppSettings.shared.todayKey else { return }
        }
        guard AppSettings.shared.hasCompletedOnboarding else { return }
        guard PhotoLibraryService.shared.hasAnyAccess else { return }
        guard let window = window, let root = window.rootViewController as? TabBarController,
              root.presentedViewController == nil else { return }
        // Tutoriel de toute première installation : il passe avant le tri du jour.
        if !AppSettings.shared.hasSeenTutorial && !force {
            TutorialViewController.presentIfNeeded(from: root)
            return
        }
        if !force {
            guard !AppSettings.shared.hasTriagedToday else { return }
        }
        triagePresentedForDay = AppSettings.shared.todayKey
        let controller = DailyTriageViewController()
        controller.modalPresentationStyle = .fullScreen
        root.present(controller, animated: true)
    }

    // MARK: - Racine

    private func refreshRootIfNeeded() {
        guard let window = window else { return }
        let root = window.rootViewController
        let status = PhotoLibraryService.shared.status
        let onboarded = AppSettings.shared.hasCompletedOnboarding

        if onboarded && PhotoLibraryService.isAuthorizedOrLimited(status) {
            if !(root is TabBarController) {
                AppRouter.setRoot(TabBarController(), animated: true)
            }
        } else if let tab = root as? TabBarController, !PhotoLibraryService.isAuthorizedOrLimited(status) {
            _ = tab
            AppRouter.setRoot(OnboardingViewController(), animated: true)
        }
    }

    private func refreshLibraryIfNeeded() {
        guard window?.rootViewController is TabBarController else { return }
        let service = PhotoLibraryService.shared
        guard !service.isLoading else { return }
        // Au lancement, la vérification vient d'être faite : on évite un second
        // balayage complet de la photothèque juste après l'écran du logo.
        guard !service.wasLoadedRecently(within: 3.0) else { return }
        service.refresh()
    }
}

// MARK: - Router

enum AppRouter {

    static func makeRoot() -> UIViewController {
        if AppSettings.shared.hasCompletedOnboarding && PhotoLibraryService.shared.hasAnyAccess {
            return TabBarController()
        }
        return OnboardingViewController()
    }

    static func setRoot(_ viewController: UIViewController, animated: Bool, completion: (() -> Void)? = nil) {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let window = scene.windows.first ?? scene.keyWindow else { return }
        if !animated {
            window.rootViewController = viewController
            window.makeKeyAndVisible()
            ThemeManager.shared.apply()
            completion?()
            return
        }
        UIView.transition(with: window, duration: 0.28,
                          options: [.transitionCrossDissolve, .allowAnimatedContent]) {
            window.rootViewController = viewController
        } completion: { _ in
            ThemeManager.shared.apply()
            refreshWindowAppearance()
            completion?()
        }
    }

    static func refreshWindowAppearance() {
        // Sens de lecture selon la langue choisie (arabe / hébreu = droite à gauche).
        let language = Localizer.shared.language
        let isRTL = language == .arabic || language == .hebrew
        let semantic: UISemanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.tintColor = ThemeManager.shared.accentColor
                if window.semanticContentAttribute != semantic {
                    window.semanticContentAttribute = semantic
                }
                if let tab = window.rootViewController as? TabBarController {
                    tab.refreshAppearance()
                }
            }
        }
    }
}

private extension UIWindowScene {
    var keyWindow: UIWindow? {
        windows.first(where: { $0.isKeyWindow }) ?? windows.first
    }
}
