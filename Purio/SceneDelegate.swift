//
//  SceneDelegate.swift
//  Purio
//

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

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
    }

    func sceneDidDisconnect(_ scene: UIScene) {}

    func sceneDidBecomeActive(_ scene: UIScene) {
        refreshLibraryIfNeeded()
    }

    func sceneWillResignActive(_ scene: UIScene) {}

    func sceneWillEnterForeground(_ scene: UIScene) {
        refreshRootIfNeeded()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {}

    // MARK: - Events

    @objc private func handleLanguageChange() {
        AppRouter.setRoot(AppRouter.makeRoot(), animated: true)
    }

    @objc private func handleAppSettingsChange() {
        ThemeManager.shared.apply()
        AppRouter.refreshWindowAppearance()
    }

    @objc private func handleBecomeActive() {
        refreshRootIfNeeded()
        refreshLibraryIfNeeded()
    }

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
        guard !PhotoLibraryService.shared.isLoading else { return }
        PhotoLibraryService.shared.refresh()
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

    static func setRoot(_ viewController: UIViewController, animated: Bool) {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let window = scene.windows.first ?? scene.keyWindow else { return }
        if !animated {
            window.rootViewController = viewController
            window.makeKeyAndVisible()
            ThemeManager.shared.apply()
            return
        }
        UIView.transition(with: window, duration: 0.28,
                          options: [.transitionCrossDissolve, .allowAnimatedContent]) {
            window.rootViewController = viewController
        } completion: { _ in
            ThemeManager.shared.apply()
            refreshWindowAppearance()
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
