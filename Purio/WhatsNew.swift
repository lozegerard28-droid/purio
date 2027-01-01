//
//  WhatsNew.swift
//  Purio
//
//  Écran « Quoi de neuf » : présente les nouveautés de la version installée,
//  une seule fois après chaque mise à jour, dans la langue choisie.
//
//  Pour une future mise à jour :
//    1. Ajouter une entrée dans `WhatsNew.releases` (version, build, clés
//       françaises des puces).
//    2. Ajouter ces clés et leurs traductions dans les tables de langue
//       (tools/add_purio_keys_*.py) et dans tools/purio_keys.json.
//  Le build installé est comparé au dernier build vu (`purio.whatsNewSeenBuild`).
//

import UIKit

// MARK: - Modèle

struct WhatsNewRelease {
    let version: String
    let build: Int
    /// Textes source en français ; Localizer les traduit dans la langue choisie.
    let highlights: [String]

    var localizedHighlights: [String] {
        highlights.map { L($0) }
    }
}

enum WhatsNew {

    /// Dernière version en premier. Chaque mise à jour ajoute son entrée ici.
    static let releases: [WhatsNewRelease] = [
        WhatsNewRelease(
            version: "1.8.0",
            build: 10,
            highlights: [
                "Écran « Quoi de neuf » : à chaque mise à jour, découvrez les nouveautés dans votre langue.",
                "Annulez un balayage en toute fidélité, y compris depuis la grille d'un mois.",
                "Récapitulatif de fin de balayage défilant, avec statistiques et partage.",
                "Résultats par date et tri du jour toujours à jour ; dates au format de votre langue.",
                "Partagez une photo directement depuis la visionneuse.",
                "Meilleur contraste des boutons, analyse plus fiable des photos iCloud et nombreux correctifs."
            ]
        )
    ]

    static let seenBuildKey = "purio.whatsNewSeenBuild"

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    static var currentBuild: Int {
        Int((Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "") ?? 0
    }

    /// Releases à montrer pour la version installée (de la plus récente à la plus ancienne).
    static var pendingReleases: [WhatsNewRelease] {
        let defaults = UserDefaults.standard
        let installed = releases.filter { $0.build <= currentBuild }
        guard defaults.object(forKey: seenBuildKey) != nil else {
            if AppSettings.shared.hasCompletedOnboarding {
                // Mise à jour d'une installation existante : montrer les nouveautés.
                return installed
            }
            // Installation neuve : rien à montrer (voir registerLaunch()).
            return []
        }
        let seen = defaults.integer(forKey: seenBuildKey)
        return installed.filter { $0.build > seen }
    }

    /// Dernière version connue à afficher depuis Réglages.
    static var latestRelease: WhatsNewRelease? {
        releases.filter { $0.build <= currentBuild }.first ?? releases.first
    }

    /// À appeler au démarrage : une installation neuve (onboarding pas encore
    /// terminé) prend le build courant comme référence sans rien afficher.
    static func registerLaunch() {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: seenBuildKey) == nil else { return }
        if !AppSettings.shared.hasCompletedOnboarding {
            defaults.set(currentBuild, forKey: seenBuildKey)
        }
    }

    /// Marque les nouveautés comme vues jusqu'au build installé.
    static func markSeen() {
        UserDefaults.standard.set(currentBuild, forKey: seenBuildKey)
    }

    /// Présente automatiquement les nouveautés en attente, une seule fois.
    static func presentIfNeeded(from root: UIViewController) {
        let pending = pendingReleases
        guard !pending.isEmpty else { return }
        guard AppSettings.shared.hasCompletedOnboarding else { return }
        guard root.presentedViewController == nil else { return }
        let controller = WhatsNewViewController(releases: pending)
        root.present(controller, animated: true)
    }

    /// Ouvre toujours la dernière version (ligne « Quoi de neuf » des Réglages).
    static func presentLatest(from presenter: UIViewController) {
        guard presenter.presentedViewController == nil, let release = latestRelease else { return }
        let controller = WhatsNewViewController(releases: [release])
        presenter.present(controller, animated: true)
    }
}

// MARK: - Écran « Quoi de neuf »

final class WhatsNewViewController: UIViewController, ThemeRefreshable, UIAdaptivePresentationControllerDelegate {

    private let releases: [WhatsNewRelease]
    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let continueButton = ActionButton(style: .primary, title: L("Continuer"), symbol: "checkmark", height: 52)
    private var cards: [CardView] = []
    private var bulletIcons: [UIImageView] = []
    private var badgeView: IconBadgeView?
    private var themeObservers: [NSObjectProtocol] = []

    init(releases: [WhatsNewRelease]) {
        self.releases = releases
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        for token in themeObservers {
            NotificationCenter.default.removeObserver(token)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        presentationController?.delegate = self

        view.addSubview(glowView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.spacing = 16
        scrollView.addSubview(contentStack)

        view.addSubview(continueButton)
        continueButton.addAction(UIAction { [weak self] _ in self?.close() }, for: .touchUpInside)

        let fullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        fullWidth.priority = UILayoutPriority(750)
        let buttonFullWidth = continueButton.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, constant: -40)
        buttonFullWidth.priority = UILayoutPriority(750)

        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: continueButton.topAnchor, constant: -12),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 28),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            fullWidth,

            continueButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            continueButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            continueButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
            continueButton.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            buttonFullWidth
        ])

        buildContent()
        applyTheme()

        let center = NotificationCenter.default
        for name in [Notification.Name.didApplyTheme, Notification.Name.didUpdateAppSettings] {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.applyTheme()
            }
            themeObservers.append(token)
        }
    }

    private func buildContent() {
        let badge = IconBadgeView(symbol: "sparkles", tint: ThemeManager.shared.accentColor, size: 64)
        badgeView = badge
        let badgeHolder = UIView()
        badgeHolder.translatesAutoresizingMaskIntoConstraints = false
        badgeHolder.addSubview(badge)
        NSLayoutConstraint.activate([
            badge.centerXAnchor.constraint(equalTo: badgeHolder.centerXAnchor),
            badge.centerYAnchor.constraint(equalTo: badgeHolder.centerYAnchor),
            badgeHolder.heightAnchor.constraint(equalToConstant: 72)
        ])
        contentStack.addArrangedSubview(badgeHolder)
        contentStack.setCustomSpacing(10, after: badgeHolder)

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = L("Quoi de neuf")
        titleLabel.font = ThemeManager.roundedScaledFont(size: 28, weight: .bold, textStyle: .title1)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits = .header
        contentStack.addArrangedSubview(titleLabel)

        for (index, release) in releases.enumerated() {
            let versionLabel = UILabel()
            versionLabel.translatesAutoresizingMaskIntoConstraints = false
            versionLabel.text = LF("Nouveautés de la version %@", release.version)
            versionLabel.font = .preferredFont(forTextStyle: .subheadline)
            versionLabel.adjustsFontForContentSizeCategory = true
            versionLabel.textColor = ThemeManager.shared.secondaryLabelColor
            versionLabel.textAlignment = .center
            versionLabel.numberOfLines = 0
            contentStack.addArrangedSubview(versionLabel)
            contentStack.setCustomSpacing(16, after: versionLabel)

            let card = CardView(radius: 22)
            cards.append(card)
            let stack = UIStackView()
            stack.translatesAutoresizingMaskIntoConstraints = false
            stack.axis = .vertical
            stack.alignment = .fill
            stack.spacing = 14
            card.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18)
            ])
            for highlight in release.localizedHighlights {
                stack.addArrangedSubview(makeBulletRow(highlight))
            }
            contentStack.addArrangedSubview(card)
            if index < releases.count - 1 {
                contentStack.setCustomSpacing(24, after: card)
            }
        }
    }

    private func makeBulletRow(_ text: String) -> UIView {
        let icon = UIImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        let config = UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold)
        icon.image = UIImage(systemName: "checkmark.circle.fill", withConfiguration: config)
        icon.tintColor = ThemeManager.shared.accentColor
        icon.contentMode = .scaleAspectFit
        icon.isAccessibilityElement = false
        icon.setContentHuggingPriority(.required, for: .horizontal)
        icon.setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 24),
            icon.heightAnchor.constraint(equalToConstant: 24)
        ])
        bulletIcons.append(icon)

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = .preferredFont(forTextStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .label
        label.numberOfLines = 0

        let row = UIStackView(arrangedSubviews: [icon, label])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 12
        return row
    }

    // MARK: - Thème

    func applyTheme() {
        let theme = ThemeManager.shared
        glowView.applyTheme()
        badgeView?.setTint(theme.accentColor)
        for icon in bulletIcons {
            icon.tintColor = theme.accentColor
        }
        for card in cards {
            card.backgroundColor = theme.elevatedCardColor
            card.layer.borderColor = theme.cardBorderColor.resolvedColor(with: card.traitCollection).cgColor
            card.layer.shadowColor = theme.shadowColor.resolvedColor(with: card.traitCollection).cgColor
        }
    }

    // MARK: - Fermeture

    private func close() {
        ThemeManager.shared.selectionHaptic()
        WhatsNew.markSeen()
        dismiss(animated: true)
    }

    /// Fermeture par glissement vers le bas : les nouveautés sont considérées comme vues.
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        WhatsNew.markSeen()
    }
}
