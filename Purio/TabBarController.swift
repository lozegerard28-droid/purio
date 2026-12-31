//
//  TabBarController.swift
//  Purio
//
//  Quatre onglets (Nettoyer, Balayage, Dates, Réglages) + bouton flottant
//  persistant vers la liste « À supprimer » avec sa pastille.
//

import UIKit

final class TabBarController: UITabBarController {

    private let floatingButton = UIButton(type: .custom)
    private let floatingGradient = CAGradientLayer()
    private let badgeLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        delegate = self
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupTabs()
        setupFloatingButton()
        configureTabBarAppearance()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChange),
                                               name: .libraryStoreDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleOpenDeleteList),
                                               name: .openDeleteListRequested, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
        updateBadge()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        floatingGradient.frame = floatingButton.bounds
        floatingGradient.cornerRadius = floatingButton.layer.cornerRadius
        updateFloatingButtonColors()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        configureTabBarAppearance()
        updateFloatingButtonColors()
    }

    // MARK: - Onglets

    private func setupTabs() {
        let home = HomeViewController()
        let swipe = SwipeSetupViewController()
        let dates = DateFinderViewController()
        let settings = SettingsViewController()

        let tabs: [(UIViewController, String, String)] = [
            (home, L("Nettoyer"), "sparkles"),
            (swipe, L("Balayage"), "hand.draw.fill"),
            (dates, L("Dates"), "calendar"),
            (settings, L("Réglages"), "gearshape.fill")
        ]

        viewControllers = tabs.map { controller, title, symbol in
            controller.title = title
            controller.navigationItem.backButtonDisplayMode = .minimal
            let nav = UINavigationController(rootViewController: controller)
            configureNavigationBar(nav)
            nav.tabBarItem = UITabBarItem(title: title,
                                          image: UIImage(systemName: symbol),
                                          selectedImage: UIImage(systemName: symbol))
            return nav
        }
    }

    private func configureNavigationBar(_ nav: UINavigationController) {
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
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemThinMaterial)
        appearance.backgroundColor = ThemeManager.shared.cardColor.withAlphaComponent(0.55)
        appearance.shadowColor = UIColor.separator.withAlphaComponent(0.28)

        let item = UITabBarItemAppearance()
        item.normal.iconColor = .secondaryLabel
        item.normal.titleTextAttributes = [
            .foregroundColor: UIColor.secondaryLabel,
            .font: ThemeManager.roundedFont(size: 10, weight: .medium)
        ]
        item.selected.iconColor = ThemeManager.shared.accentColor
        item.selected.titleTextAttributes = [
            .foregroundColor: ThemeManager.shared.accentColor,
            .font: ThemeManager.roundedFont(size: 10, weight: .semibold)
        ]
        appearance.stackedLayoutAppearance = item
        appearance.inlineLayoutAppearance = item
        appearance.compactInlineLayoutAppearance = item
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = ThemeManager.shared.accentColor
        tabBar.unselectedItemTintColor = .secondaryLabel
    }

    // MARK: - Bouton flottant « À supprimer »

    private func setupFloatingButton() {
        floatingButton.translatesAutoresizingMaskIntoConstraints = false
        floatingButton.layer.cornerRadius = 29
        floatingButton.layer.cornerCurve = .continuous
        floatingButton.layer.shadowColor = ThemeManager.shared.accentColor.cgColor
        floatingButton.layer.shadowOpacity = 0.40
        floatingButton.layer.shadowRadius = 14
        floatingButton.layer.shadowOffset = CGSize(width: 0, height: 7)
        floatingButton.layer.borderWidth = 1.5
        floatingButton.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        floatingGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        floatingGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        floatingGradient.cornerRadius = 29
        floatingButton.layer.insertSublayer(floatingGradient, at: 0)
        floatingButton.setImage(UIImage(systemName: "trash.fill",
                                        withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .semibold)),
                                for: .normal)
        floatingButton.tintColor = .white
        floatingButton.accessibilityLabel = L("Liste à supprimer")
        floatingButton.addAction(UIAction { [weak self] _ in
            ThemeManager.shared.selectionHaptic()
            self?.presentDeleteList()
        }, for: .touchUpInside)
        floatingButton.addAction(UIAction { [weak self] _ in
            guard ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self?.floatingButton.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
            }
        }, for: .touchDown)
        floatingButton.addAction(UIAction { [weak self] _ in
            guard ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.32, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5,
                           options: [.beginFromCurrentState, .allowUserInteraction]) {
                self?.floatingButton.transform = .identity
            }
        }, for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        view.addSubview(floatingButton)

        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeLabel.font = ThemeManager.roundedFont(size: 11, weight: .bold)
        badgeLabel.textColor = .white
        badgeLabel.textAlignment = .center
        badgeLabel.backgroundColor = ThemeManager.shared.destructiveColor
        badgeLabel.layer.cornerRadius = 10
        badgeLabel.layer.masksToBounds = true
        badgeLabel.layer.borderWidth = 2
        badgeLabel.layer.borderColor = ThemeManager.shared.cardColor.resolvedColor(with: traitCollection).cgColor
        badgeLabel.isHidden = true
        view.addSubview(badgeLabel)

        NSLayoutConstraint.activate([
            floatingButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            floatingButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -18),
            floatingButton.widthAnchor.constraint(equalToConstant: 58),
            floatingButton.heightAnchor.constraint(equalToConstant: 58),

            badgeLabel.centerXAnchor.constraint(equalTo: floatingButton.trailingAnchor, constant: -2),
            badgeLabel.centerYAnchor.constraint(equalTo: floatingButton.topAnchor, constant: 2),
            badgeLabel.heightAnchor.constraint(equalToConstant: 20),
            badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 20)
        ])
        updateFloatingButtonColors()
    }

    private func updateFloatingButtonColors() {
        floatingGradient.colors = ThemeManager.shared.accentGradientPair
        floatingGradient.frame = floatingButton.bounds
        floatingGradient.cornerRadius = floatingButton.layer.cornerRadius
        floatingButton.layer.shadowColor = ThemeManager.shared.accentColor.cgColor
        badgeLabel.layer.borderColor = ThemeManager.shared.cardColor.resolvedColor(with: traitCollection).cgColor
        badgeLabel.backgroundColor = ThemeManager.shared.destructiveColor
    }

    private func updateBadge() {
        let count = LibraryStore.shared.pendingCount
        badgeLabel.isHidden = count == 0
        badgeLabel.text = count > 99 ? "99+" : "\(count)"
        floatingButton.accessibilityValue = LCount("%d élément à supprimer", "%d éléments à supprimer", count)
    }

    // MARK: - Présentation de la liste

    func presentDeleteList() {
        guard presentedViewController == nil else { return }
        let nav = UINavigationController(rootViewController: DeleteListViewController())
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
        present(nav, animated: true)
    }

    // MARK: - Refresh

    func refreshAppearance() {
        configureTabBarAppearance()
        for case let nav as UINavigationController in viewControllers ?? [] {
            nav.navigationBar.tintColor = ThemeManager.shared.accentColor
            for controller in nav.viewControllers {
                (controller as? ThemeRefreshable)?.applyTheme()
            }
        }
        updateFloatingButtonColors()
        updateBadge()
    }

    @objc private func handleStoreChange() {
        updateBadge()
    }

    @objc private func handleSettingsChange() {
        refreshAppearance()
    }

    @objc private func handleOpenDeleteList() {
        presentDeleteList()
    }
}

extension TabBarController: UITabBarControllerDelegate {
    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        ThemeManager.shared.selectionHaptic()
    }
}
