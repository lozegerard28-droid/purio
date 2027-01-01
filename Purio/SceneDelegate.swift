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
    private var didPresentDailyTriage = false

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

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
                self?.presentDailyTriageIfNeeded()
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
        // le prochain démarrage n'ait qu'à comparer.
        if PhotoLibraryService.shared.isLoaded {
            LibraryStateStore.shared.save(items: PhotoLibraryService.shared.items)
        }
    }

    // MARK: - Événements

    @objc private func handleLanguageChange() {
        AppRouter.setRoot(AppRouter.makeRoot(), animated: true)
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
        AnalysisCenter.shared.startIfNeeded()
    }

    // MARK: - Tri du jour au démarrage

    /// Affiche la page « Aujourd'hui, avant » au démarrage si le tri du jour
    /// n'a pas été fait aujourd'hui. Ne fait rien sinon.
    private func presentDailyTriageIfNeeded() {
        guard !didPresentDailyTriage else { return }
        guard AppSettings.shared.hasCompletedOnboarding else { return }
        guard PhotoLibraryService.shared.hasAnyAccess else { return }
        guard let window = window, let root = window.rootViewController as? TabBarController,
              root.presentedViewController == nil else { return }
        // Tutoriel de toute première installation : il passe avant le tri du jour.
        if !AppSettings.shared.hasSeenTutorial {
            TutorialViewController.presentIfNeeded(from: root)
            return
        }
        guard !AppSettings.shared.hasTriagedToday else { return }
        didPresentDailyTriage = true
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
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.tintColor = ThemeManager.shared.accentColor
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
