//
//  TabBarController.swift
//  Purio
//
//  Cinq onglets : Nettoyer, Balayage, À supprimer (corbeille toujours visible
//  avec pastille de compteur), Dates et Réglages.
//

import UIKit

final class TabBarController: UITabBarController {

    private var deleteNav: UINavigationController?
    private static let deleteTabIndex = 2

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupTabs()
        configureTabBarAppearance()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChange),
                                               name: .libraryStoreDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleOpenDeleteList),
                                               name: .openDeleteListRequested, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
        updateBadge()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        configureTabBarAppearance()
    }

    // MARK: - Onglets

    private func setupTabs() {
        let home = HomeViewController()
        let swipe = SwipeSetupViewController()
        let deleteList = DeleteListViewController()
        let dates = DateFinderViewController()
        let settings = SettingsViewController()

        let tabs: [(UIViewController, String, String)] = [
            (home, L("Nettoyer"), "sparkles"),
            (swipe, L("Balayage"), "hand.draw.fill"),
            (deleteList, L("À supprimer"), "trash.fill"),
            (dates, L("Dates"), "calendar"),
            (settings, L("Réglages"), "gearshape.fill")
        ]

        viewControllers = tabs.map { controller, title, symbol in
            controller.title = title
            controller.navigationItem.backButtonDisplayMode = .minimal
            let nav = UINavigationController(rootViewController: controller)
            configureNavigationBar(nav)
            let image = UIImage(systemName: symbol,
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))
            nav.tabBarItem = UITabBarItem(title: title, image: image, selectedImage: image)
            if controller is DeleteListViewController {
                nav.tabBarItem.accessibilityLabel = L("Liste à supprimer")
                deleteNav = nav
            }
            return nav
        }
    }

    func configureNavigationBar(_ nav: UINavigationController) {
        nav.navigationBar.tintColor = ThemeManager.shared.accentColor
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [
            .font: ThemeManager.roundedFont(size: 17, weight: .semibold),
            .foregroundColor: UIColor.label
        ]
        nav.navigationBar.standardAppearance = appearance
        nav.navigationBar.scrollEdgeAppearance = appearance
        nav.navigationBar.compactAppearance = appearance
    }

    func configureTabBarAppearance() {
        let theme = ThemeManager.shared
        let accent = theme.accentColor
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemThinMaterial)
        // Barre en verre discret sur le fond fluide : blanche laiteuse en clair,
        // ardoise profonde en sombre.
        appearance.backgroundColor = theme.cardColor.withAlphaComponent(theme.isDark ? 0.42 : 0.62)
        appearance.shadowColor = UIColor.separator.withAlphaComponent(0.24)

        let item = UITabBarItemAppearance()
        item.normal.iconColor = .secondaryLabel
        item.normal.titleTextAttributes = [
            .foregroundColor: UIColor.secondaryLabel,
            .font: ThemeManager.roundedFont(size: 9.5, weight: .medium)
        ]
        item.selected.iconColor = accent
        item.selected.titleTextAttributes = [
            .foregroundColor: accent,
            .font: ThemeManager.roundedFont(size: 9.5, weight: .semibold)
        ]
        appearance.stackedLayoutAppearance = item
        appearance.inlineLayoutAppearance = item
        appearance.compactInlineLayoutAppearance = item
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = accent
        tabBar.unselectedItemTintColor = .secondaryLabel
        tabBar.isTranslucent = true
    }

    // MARK: - Pastille de l'onglet « À supprimer »

    private func updateBadge() {
        guard let item = deleteNav?.tabBarItem else { return }
        let count = LibraryStore.shared.pendingCount
        item.badgeValue = count == 0 ? nil : (count > 99 ? "99+" : "\(count)")
        item.badgeColor = ThemeManager.shared.destructiveColor
        item.accessibilityValue = LCount("%d élément à supprimer", "%d éléments à supprimer", count)
    }

    // MARK: - Refresh

    func refreshAppearance() {
        configureTabBarAppearance()
        for case let nav as UINavigationController in viewControllers ?? [] {
            configureNavigationBar(nav)
            for controller in nav.viewControllers {
                (controller as? ThemeRefreshable)?.applyTheme()
            }
        }
        updateBadge()
    }

    @objc private func handleStoreChange() {
        updateBadge()
    }

    @objc private func handleSettingsChange() {
        refreshAppearance()
    }

    @objc private func handleOpenDeleteList() {
        if presentedViewController != nil {
            dismiss(animated: false) { [weak self] in
                self?.selectDeleteTab()
            }
        } else {
            selectDeleteTab()
        }
    }

    private func selectDeleteTab() {
        guard let controllers = viewControllers, controllers.count > Self.deleteTabIndex else { return }
        _ = deleteNav?.popToRootViewController(animated: false)
        ThemeManager.shared.selectionHaptic()
        selectedIndex = Self.deleteTabIndex
    }
}

extension TabBarController: UITabBarControllerDelegate {
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        ThemeManager.shared.selectionHaptic()
    }
}
