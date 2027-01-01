//
//  OnboardingViewController.swift
//  Purio
//
//  Premier lancement : présente Purio et demande l'accès à toutes les photos.
//  Gère aussi l'accès limité et l'accès refusé (ouverture des Réglages iOS).
//

import UIKit
import Photos

final class OnboardingViewController: UIViewController {

    private enum ScreenState {
        case welcome
        case limited
        case denied
    }

    private var state: ScreenState = .welcome
    private var didComplete = false
    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var foregroundObserver: NSObjectProtocol?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupLayout()
        render(.welcome)
        foregroundObserver = NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification,
                                                                     object: nil, queue: .main) { [weak self] _ in
            self?.refreshForStatus()
        }
    }

    deinit {
        if let observer = foregroundObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Disposition

    private func setupLayout() {
        view.addSubview(glowView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 14
        scrollView.addSubview(contentStack)

        let contentFullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -48)
        contentFullWidth.priority = UILayoutPriority(750)
        contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680).isActive = true
        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 24),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 24),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -24)
        ])
    }

    private func centered(_ child: UIView) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(child)
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: container.topAnchor),
            child.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            child.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            child.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor),
            child.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor)
        ])
        return container
    }

    private func makeLogoRow(top: CGFloat, bottom: CGFloat) -> UIView {
        let tile = AppIconTileView(size: 108, cornerRadius: 26, image: PurioAssets.logo, symbol: "photo.on.rectangle.angled")

        // Ombre portée douce autour du logo (la tuile garde ses coins arrondis).
        let shadowHost = UIView()
        shadowHost.translatesAutoresizingMaskIntoConstraints = false
        shadowHost.layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        shadowHost.layer.shadowOpacity = 1
        shadowHost.layer.shadowRadius = 20
        shadowHost.layer.shadowOffset = CGSize(width: 0, height: 10)
        shadowHost.layer.shadowPath = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 108, height: 108), cornerRadius: 26).cgPath
        shadowHost.addSubview(tile)
        NSLayoutConstraint.activate([
            shadowHost.widthAnchor.constraint(equalToConstant: 108),
            shadowHost.heightAnchor.constraint(equalToConstant: 108),
            tile.topAnchor.constraint(equalTo: shadowHost.topAnchor),
            tile.bottomAnchor.constraint(equalTo: shadowHost.bottomAnchor),
            tile.leadingAnchor.constraint(equalTo: shadowHost.leadingAnchor),
            tile.trailingAnchor.constraint(equalTo: shadowHost.trailingAnchor)
        ])

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(shadowHost)
        NSLayoutConstraint.activate([
            shadowHost.topAnchor.constraint(equalTo: container.topAnchor, constant: top),
            shadowHost.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -bottom),
            shadowHost.centerXAnchor.constraint(equalTo: container.centerXAnchor)
        ])
        return container
    }

    private func makeFeatureRow(symbol: String, title: String, detail: String) -> UIView {
        let badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 40)
        let titleLabel = UILabel()
        titleLabel.font = ThemeManager.roundedScaledFont(size: 16, weight: .semibold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.numberOfLines = 0
        let detailLabel = UILabel()
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = .secondaryLabel
        detailLabel.text = detail
        detailLabel.numberOfLines = 0
        let textStack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        let row = UIStackView(arrangedSubviews: [badge, textStack])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        return row
    }

    private func makeCenteredTitle(_ text: String, size: CGFloat = 32) -> UILabel {
        let label = UILabel()
        label.font = ThemeManager.roundedScaledFont(size: size, weight: .bold, textStyle: .largeTitle)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .label
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }

    private func makeCenteredSubtitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .secondaryLabel
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }

    private func makeSpacer(_ height: CGFloat) -> UIView {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: height).isActive = true
        return view
    }

    // MARK: - Contenu selon l'état

    private func render(_ newState: ScreenState) {
        state = newState
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        switch newState {
        case .welcome:
            renderWelcome()
        case .limited:
            renderLimited()
        case .denied:
            renderDenied()
        }
    }

    private func renderWelcome() {
        contentStack.addArrangedSubview(makeLogoRow(top: 6, bottom: 0))
        contentStack.setCustomSpacing(16, after: contentStack.arrangedSubviews.last!)

        contentStack.addArrangedSubview(makeCenteredTitle("Purio", size: 38))
        let subtitle = makeCenteredSubtitle(L("Vos photos, en pleine clarté."))
        contentStack.addArrangedSubview(subtitle)
        contentStack.setCustomSpacing(20, after: subtitle)

        let featuresCard = CardView(radius: 24)
        let featuresStack = UIStackView()
        featuresStack.translatesAutoresizingMaskIntoConstraints = false
        featuresStack.axis = .vertical
        featuresStack.spacing = 18
        featuresStack.addArrangedSubview(makeFeatureRow(symbol: "square.on.square",
                                                        title: L("Doublons et photos similaires"),
                                                        detail: L("Repérez les copies et les photos presque identiques.")))
        featuresStack.addArrangedSubview(makeFeatureRow(symbol: "sparkles",
                                                        title: L("Captures, floues, Live et vidéos"),
                                                        detail: L("Retrouvez les captures d'écran, les photos floues, les Live Photos et les grosses vidéos.")))
        featuresStack.addArrangedSubview(makeFeatureRow(symbol: "hand.draw.fill",
                                                        title: L("Balayage façon Tinder"),
                                                        detail: L("Glissez à droite pour garder, à gauche pour supprimer. Par jour, par plage de dates ou au hasard.")))
        featuresCard.addSubview(featuresStack)
        NSLayoutConstraint.activate([
            featuresStack.topAnchor.constraint(equalTo: featuresCard.topAnchor, constant: 20),
            featuresStack.bottomAnchor.constraint(equalTo: featuresCard.bottomAnchor, constant: -20),
            featuresStack.leadingAnchor.constraint(equalTo: featuresCard.leadingAnchor, constant: 16),
            featuresStack.trailingAnchor.constraint(equalTo: featuresCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(featuresCard)

        let privacyCard = CardView(radius: 20)
        let privacyRow = UIStackView()
        privacyRow.translatesAutoresizingMaskIntoConstraints = false
        privacyRow.axis = .horizontal
        privacyRow.alignment = .center
        privacyRow.spacing = 12
        let lockBadge = IconBadgeView(symbol: "lock.shield.fill", tint: ThemeManager.shared.successColor, size: 38)
        let privacyLabel = makeCenteredSubtitle(L("Vos photos restent sur votre iPhone. Rien n'est envoyé sur Internet."))
        privacyLabel.textAlignment = .left
        privacyRow.addArrangedSubview(lockBadge)
        privacyRow.addArrangedSubview(privacyLabel)
        privacyCard.addSubview(privacyRow)
        NSLayoutConstraint.activate([
            privacyRow.topAnchor.constraint(equalTo: privacyCard.topAnchor, constant: 16),
            privacyRow.bottomAnchor.constraint(equalTo: privacyCard.bottomAnchor, constant: -16),
            privacyRow.leadingAnchor.constraint(equalTo: privacyCard.leadingAnchor, constant: 16),
            privacyRow.trailingAnchor.constraint(equalTo: privacyCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(privacyCard)
        contentStack.setCustomSpacing(20, after: privacyCard)

        let allowButton = ActionButton(style: .primary, title: L("Autoriser l'accès aux photos"),
                                       symbol: "photo.on.rectangle", height: 56)
        allowButton.addAction(UIAction { [weak self] _ in
            self?.requestPhotoAccess()
        }, for: .touchUpInside)
        contentStack.addArrangedSubview(allowButton)
        contentStack.setCustomSpacing(14, after: allowButton)

        let note = makeCenteredSubtitle(L("Choisissez « Accès complet » dans la fenêtre d'iOS pour que Purio analyse toute votre photothèque. Vous pourrez changer d'avis à tout moment dans les Réglages."))
        contentStack.addArrangedSubview(note)
    }

    private func renderLimited() {
        contentStack.addArrangedSubview(makeLogoRow(top: 10, bottom: 0))
        contentStack.setCustomSpacing(14, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(makeCenteredTitle(L("Accès limité")))
        contentStack.addArrangedSubview(makeCenteredSubtitle(L("Purio ne voit qu'une partie de vos photos. Pour nettoyer toute votre photothèque, autorisez l'accès complet.")))
        contentStack.addArrangedSubview(makeSpacer(6))

        let card = CardView(radius: 24)
        let text = UIStackView()
        text.translatesAutoresizingMaskIntoConstraints = false
        text.axis = .vertical
        text.spacing = 10
        let stepsTitle = UILabel()
        stepsTitle.font = ThemeManager.roundedScaledFont(size: 16, weight: .semibold, textStyle: .headline)
        stepsTitle.textColor = .label
        stepsTitle.text = L("Comment activer l'accès complet")
        stepsTitle.numberOfLines = 0
        let steps = makeCenteredSubtitle(L("1. Touchez « Ouvrir les Réglages ».\n2. Touchez « Photos ».\n3. Choisissez « Accès complet ».\n4. Revenez dans Purio."))
        steps.textAlignment = .left
        text.addArrangedSubview(stepsTitle)
        text.addArrangedSubview(steps)
        card.addSubview(text)
        NSLayoutConstraint.activate([
            text.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            text.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
            text.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            text.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18)
        ])
        contentStack.addArrangedSubview(card)
        contentStack.setCustomSpacing(18, after: card)

        let openButton = ActionButton(style: .primary, title: L("Ouvrir les Réglages"), symbol: "gearshape.fill", height: 54)
        openButton.addAction(UIAction { [weak self] _ in self?.openSettings() }, for: .touchUpInside)
        contentStack.addArrangedSubview(openButton)

        let continueButton = ActionButton(style: .outline, title: L("Continuer avec l'accès limité"), height: 52)
        continueButton.addAction(UIAction { [weak self] _ in self?.completeOnboarding() }, for: .touchUpInside)
        contentStack.addArrangedSubview(continueButton)
    }

    private func renderDenied() {
        contentStack.addArrangedSubview(makeLogoRow(top: 10, bottom: 0))
        contentStack.setCustomSpacing(14, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(makeCenteredTitle(L("Accès refusé")))
        contentStack.addArrangedSubview(makeCenteredSubtitle(L("Purio a besoin d'accéder à votre photothèque pour trouver les doublons, les photos similaires, les captures et les photos floues.")))
        contentStack.addArrangedSubview(makeSpacer(6))

        let card = CardView(radius: 24)
        let text = makeCenteredSubtitle(L("Ouvrez les Réglages de l'iPhone, touchez Purio puis Photos, et choisissez « Accès complet ». Vos photos ne quittent jamais votre iPhone."))
        text.textAlignment = .left
        card.addSubview(text)
        NSLayoutConstraint.activate([
            text.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            text.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
            text.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            text.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18)
        ])
        contentStack.addArrangedSubview(card)
        contentStack.setCustomSpacing(18, after: card)

        let openButton = ActionButton(style: .primary, title: L("Ouvrir les Réglages"), symbol: "gearshape.fill", height: 54)
        openButton.addAction(UIAction { [weak self] _ in self?.openSettings() }, for: .touchUpInside)
        contentStack.addArrangedSubview(openButton)

        let retryButton = ActionButton(style: .outline, title: L("Réessayer"), height: 52)
        retryButton.addAction(UIAction { [weak self] _ in self?.requestPhotoAccess() }, for: .touchUpInside)
        contentStack.addArrangedSubview(retryButton)
    }

    // MARK: - Actions

    private func requestPhotoAccess() {
        ThemeManager.shared.selectionHaptic()
        PhotoLibraryService.shared.requestAccess { [weak self] status in
            guard let self = self else { return }
            switch status {
            case .authorized:
                self.completeOnboarding()
            case .limited:
                self.render(.limited)
            case .denied, .restricted:
                self.render(.denied)
            case .notDetermined:
                break
            @unknown default:
                break
            }
        }
    }

    private func refreshForStatus() {
        guard state != .welcome else { return }
        let status = PhotoLibraryService.shared.status
        if PhotoLibraryService.isAuthorizedOrLimited(status) {
            completeOnboarding()
        }
    }

    private func openSettings() {
        ThemeManager.shared.selectionHaptic()
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func completeOnboarding() {
        guard !didComplete else { return }
        didComplete = true
        AppSettings.shared.hasCompletedOnboarding = true
        PhotoLibraryService.shared.refresh()
        AppRouter.setRoot(TabBarController(), animated: true) {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first,
                  let root = window.rootViewController as? TabBarController else { return }
            TutorialViewController.presentIfNeeded(from: root)
        }
    }
}

// MARK: - Tutoriel de toute première installation (V1.7.0)

/// Présenté automatiquement une seule fois, après l'accueil et l'accès aux
/// photos d'une toute première installation. Les utilisateurs déjà installés
/// ne le voient jamais automatiquement (drapeau migré dans AppSettings).
final class TutorialViewController: UIViewController {

    private struct Step {
        let symbol: String
        let title: String
        let detail: String
    }

    private let steps: [Step] = [
        Step(symbol: "sparkles",
             title: L("Bienvenue dans Purio"),
             detail: L("Purio nettoie votre photothèque directement sur votre iPhone. Vos photos ne sont jamais envoyées sur Internet.")),
        Step(symbol: "hand.draw.fill",
             title: L("Nettoyer et balayer"),
             detail: L("Choisissez une catégorie (doublons, photos similaires, captures, photos floues, Live Photos, vidéos), puis touchez « Balayer ».")),
        Step(symbol: "trash.fill",
             title: L("À supprimer"),
             detail: L("Glissez une photo à droite pour la garder, à gauche pour l'ajouter à la liste à supprimer. Vérifiez la liste, puis confirmez : iOS la place dans « Supprimées récemment » pendant 30 jours.")),
        Step(symbol: "calendar",
             title: L("Dates"),
             detail: L("Retrouvez le même jour toutes les années ou une plage de dates pour trier vos souvenirs, par exemple vos étés passés.")),
        Step(symbol: "paintpalette.fill",
             title: L("Apparence et couleurs"),
             detail: L("Dans Réglages, choisissez le thème, un fond en dégradé ou en couleur unique, une couleur distincte pour les boutons et leur opacité."))
    ]

    private let backgroundView = FluidBackgroundView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let card = CardView(radius: 28)
    private let badgeHolder = UIView()
    private var badgeView: IconBadgeView?
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let dotsStack = UIStackView()
    private var dotViews: [UIView] = []
    private let nextButton = ActionButton(style: .primary, title: L("Suivant"), symbol: "arrow.right", height: 54)
    private let skipButton = UIButton(type: .system)
    private var index = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupLayout()
        render(animated: false)
    }

    private func setupLayout() {
        view.addSubview(backgroundView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .fill
        contentStack.spacing = 18
        scrollView.addSubview(contentStack)

        skipButton.translatesAutoresizingMaskIntoConstraints = false
        skipButton.setTitle(L("Passer"), for: .normal)
        skipButton.titleLabel?.font = ThemeManager.roundedScaledFont(size: 15, weight: .semibold, textStyle: .subheadline)
        skipButton.setTitleColor(ThemeManager.shared.accentColor, for: .normal)
        skipButton.addAction(UIAction { [weak self] _ in self?.finish() }, for: .touchUpInside)
        view.addSubview(skipButton)

        badgeHolder.translatesAutoresizingMaskIntoConstraints = false
        badgeHolder.heightAnchor.constraint(equalToConstant: 92).isActive = true
        badgeHolder.widthAnchor.constraint(equalToConstant: 92).isActive = true

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 26, weight: .bold, textStyle: .title1)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.font = .preferredFont(forTextStyle: .body)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = .secondaryLabel
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 0

        dotsStack.translatesAutoresizingMaskIntoConstraints = false
        dotsStack.axis = .horizontal
        dotsStack.alignment = .center
        dotsStack.spacing = 8
        for _ in steps.indices {
            let dot = UIView()
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.layer.cornerRadius = 4
            dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 8).isActive = true
            dotsStack.addArrangedSubview(dot)
            dotViews.append(dot)
        }

        let cardStack = UIStackView(arrangedSubviews: [badgeHolder, titleLabel, detailLabel, dotsStack])
        cardStack.translatesAutoresizingMaskIntoConstraints = false
        cardStack.axis = .vertical
        cardStack.alignment = .center
        cardStack.spacing = 14
        cardStack.setCustomSpacing(20, after: badgeHolder)
        cardStack.setCustomSpacing(18, after: detailLabel)
        card.addSubview(cardStack)
        NSLayoutConstraint.activate([
            cardStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 28),
            cardStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -24),
            cardStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            cardStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            detailLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 420)
        ])

        nextButton.addAction(UIAction { [weak self] _ in self?.advance() }, for: .touchUpInside)
        contentStack.addArrangedSubview(card)
        contentStack.addArrangedSubview(nextButton)

        let fullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        fullWidth.priority = UILayoutPriority(750)
        NSLayoutConstraint.activate([
            backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            skipButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            skipButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 48),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            fullWidth
        ])
    }

    private func render(animated: Bool) {
        guard index >= 0, index < steps.count else { return }
        let step = steps[index]
        let badge = IconBadgeView(symbol: step.symbol, tint: ThemeManager.shared.accentColor, size: 88)
        badgeView?.removeFromSuperview()
        badgeView = badge
        badgeHolder.addSubview(badge)
        NSLayoutConstraint.activate([
            badge.centerXAnchor.constraint(equalTo: badgeHolder.centerXAnchor),
            badge.centerYAnchor.constraint(equalTo: badgeHolder.centerYAnchor)
        ])
        let apply = {
            self.titleLabel.text = step.title
            self.detailLabel.text = step.detail
            let isLast = self.index == self.steps.count - 1
            self.nextButton.setTitleText(isLast ? L("Commencer") : L("Suivant"))
            self.nextButton.setSymbol(isLast ? "checkmark" : "arrow.right")
            self.skipButton.isHidden = isLast
            self.refreshDots()
        }
        if animated, ThemeManager.shared.animationsEnabled {
            UIView.transition(with: card, duration: 0.24,
                              options: [.transitionCrossDissolve, .allowUserInteraction],
                              animations: apply)
        } else {
            apply()
        }
    }

    private func refreshDots() {
        for (dotIndex, dot) in dotViews.enumerated() {
            let active = dotIndex == index
            dot.backgroundColor = active ? ThemeManager.shared.accentColor : ThemeManager.shared.trackColor
            dot.transform = active ? CGAffineTransform(scaleX: 1.25, y: 1.25) : .identity
        }
    }

    private func advance() {
        ThemeManager.shared.selectionHaptic()
        guard index < steps.count - 1 else {
            finish()
            return
        }
        index += 1
        render(animated: true)
    }

    private func finish() {
        AppSettings.shared.hasSeenTutorial = true
        dismiss(animated: true)
    }

    /// Affiche le tutoriel seulement si l'accueil est terminé et que le
    /// tutoriel n'a jamais été vu (première installation).
    static func presentIfNeeded(from presenter: UIViewController) {
        guard AppSettings.shared.hasCompletedOnboarding, !AppSettings.shared.hasSeenTutorial else { return }
        guard presenter.presentedViewController == nil else { return }
        let tutorial = TutorialViewController()
        tutorial.modalPresentationStyle = .fullScreen
        presenter.present(tutorial, animated: true)
    }
}
