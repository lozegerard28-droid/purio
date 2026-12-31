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
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var logoView: UIView?
    private var logoGradient: CAGradientLayer?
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

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let gradient = logoGradient, let logo = logoView {
            gradient.frame = logo.bounds
        }
    }

    // MARK: - Disposition

    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 14
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 26),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 24),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -24)
        ])
    }

    private func makeLogo() -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.layer.cornerRadius = 24
        container.layer.cornerCurve = .continuous
        container.clipsToBounds = true
        let gradient = CAGradientLayer()
        gradient.colors = [
            UIColor(red: 0.36, green: 0.76, blue: 1.00, alpha: 1).cgColor,
            UIColor(red: 0.10, green: 0.55, blue: 0.98, alpha: 1).cgColor
        ]
        gradient.startPoint = CGPoint(x: 0.1, y: 0.0)
        gradient.endPoint = CGPoint(x: 0.9, y: 1.0)
        container.layer.addSublayer(gradient)
        logoGradient = gradient
        logoView = container

        let icon = UIImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.image = UIImage(systemName: "photo.on.rectangle.angled",
                             withConfiguration: UIImage.SymbolConfiguration(pointSize: 38, weight: .semibold))
        icon.tintColor = .white
        icon.contentMode = .center
        container.addSubview(icon)

        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: 92),
            container.heightAnchor.constraint(equalToConstant: 92),
            icon.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        return container
    }

    private func makeLogoRow(top: CGFloat, bottom: CGFloat) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let logo = makeLogo()
        container.addSubview(logo)
        NSLayoutConstraint.activate([
            logo.topAnchor.constraint(equalTo: container.topAnchor, constant: top),
            logo.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -bottom),
            logo.centerXAnchor.constraint(equalTo: container.centerXAnchor)
        ])
        return container
    }

    private func makeFeatureRow(symbol: String, title: String, detail: String) -> UIView {
        let badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 40)
        let titleLabel = UILabel()
        titleLabel.font = ThemeManager.roundedFont(size: 16, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.numberOfLines = 0
        let detailLabel = UILabel()
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = .secondaryLabel
        detailLabel.text = detail
        detailLabel.numberOfLines = 0
        let textStack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        textStack.axis = .vertical
        textStack.spacing = 1
        let row = UIStackView(arrangedSubviews: [badge, textStack])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        return row
    }

    private func makeCenteredTitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.font = ThemeManager.roundedFont(size: 30, weight: .bold)
        label.textColor = .label
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    private func makeCenteredSubtitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = .secondaryLabel
        label.text = text
        label.numberOfLines = 0
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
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
        logoView = nil
        logoGradient = nil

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
        contentStack.addArrangedSubview(makeLogoRow(top: 4, bottom: 6))

        contentStack.addArrangedSubview(makeCenteredTitle("Purio"))
        contentStack.addArrangedSubview(makeCenteredSubtitle(L("Vos photos, en pleine clarté.")))
        contentStack.addArrangedSubview(makeSpacer(8))

        let featuresCard = CardView(radius: 18)
        let featuresStack = UIStackView()
        featuresStack.translatesAutoresizingMaskIntoConstraints = false
        featuresStack.axis = .vertical
        featuresStack.spacing = 16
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
            featuresStack.topAnchor.constraint(equalTo: featuresCard.topAnchor, constant: 18),
            featuresStack.bottomAnchor.constraint(equalTo: featuresCard.bottomAnchor, constant: -18),
            featuresStack.leadingAnchor.constraint(equalTo: featuresCard.leadingAnchor, constant: 16),
            featuresStack.trailingAnchor.constraint(equalTo: featuresCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(featuresCard)

        let privacyCard = CardView(radius: 16)
        let privacyRow = UIStackView()
        privacyRow.translatesAutoresizingMaskIntoConstraints = false
        privacyRow.axis = .horizontal
        privacyRow.alignment = .center
        privacyRow.spacing = 12
        let lockBadge = IconBadgeView(symbol: "lock.shield.fill", tint: ThemeManager.shared.successColor, size: 36)
        let privacyLabel = makeCenteredSubtitle(L("Vos photos restent sur votre iPhone. Rien n'est envoyé sur Internet."))
        privacyLabel.textAlignment = .left
        privacyRow.addArrangedSubview(lockBadge)
        privacyRow.addArrangedSubview(privacyLabel)
        privacyCard.addSubview(privacyRow)
        NSLayoutConstraint.activate([
            privacyRow.topAnchor.constraint(equalTo: privacyCard.topAnchor, constant: 14),
            privacyRow.bottomAnchor.constraint(equalTo: privacyCard.bottomAnchor, constant: -14),
            privacyRow.leadingAnchor.constraint(equalTo: privacyCard.leadingAnchor, constant: 14),
            privacyRow.trailingAnchor.constraint(equalTo: privacyCard.trailingAnchor, constant: -14)
        ])
        contentStack.addArrangedSubview(privacyCard)
        contentStack.addArrangedSubview(makeSpacer(4))

        let allowButton = ActionButton(style: .primary, title: L("Autoriser l'accès aux photos"),
                                       symbol: "photo.on.rectangle", height: 54)
        allowButton.addAction(UIAction { [weak self] _ in
            self?.requestPhotoAccess()
        }, for: .touchUpInside)
        contentStack.addArrangedSubview(allowButton)

        let note = makeCenteredSubtitle(L("Choisissez « Accès complet » dans la fenêtre d'iOS pour que Purio analyse toute votre photothèque. Vous pourrez changer d'avis à tout moment dans les Réglages."))
        contentStack.addArrangedSubview(note)
    }

    private func renderLimited() {
        contentStack.addArrangedSubview(makeLogoRow(top: 18, bottom: 8))
        contentStack.addArrangedSubview(makeCenteredTitle(L("Accès limité")))
        contentStack.addArrangedSubview(makeCenteredSubtitle(L("Purio ne voit qu'une partie de vos photos. Pour nettoyer toute votre photothèque, autorisez l'accès complet.")))
        contentStack.addArrangedSubview(makeSpacer(6))

        let card = CardView(radius: 18)
        let text = UIStackView()
        text.translatesAutoresizingMaskIntoConstraints = false
        text.axis = .vertical
        text.spacing = 10
        let stepsTitle = UILabel()
        stepsTitle.font = ThemeManager.roundedFont(size: 16, weight: .semibold)
        stepsTitle.textColor = .label
        stepsTitle.text = L("Comment activer l'accès complet")
        let steps = makeCenteredSubtitle(L("1. Touchez « Ouvrir les Réglages ».\n2. Touchez « Photos ».\n3. Choisissez « Accès complet ».\n4. Revenez dans Purio."))
        steps.textAlignment = .left
        text.addArrangedSubview(stepsTitle)
        text.addArrangedSubview(steps)
        card.addSubview(text)
        NSLayoutConstraint.activate([
            text.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            text.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            text.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            text.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(card)
        contentStack.addArrangedSubview(makeSpacer(4))

        let openButton = ActionButton(style: .primary, title: L("Ouvrir les Réglages"), symbol: "gearshape.fill", height: 54)
        openButton.addAction(UIAction { [weak self] _ in self?.openSettings() }, for: .touchUpInside)
        contentStack.addArrangedSubview(openButton)

        let continueButton = ActionButton(style: .outline, title: L("Continuer avec l'accès limité"), height: 50)
        continueButton.addAction(UIAction { [weak self] _ in self?.completeOnboarding() }, for: .touchUpInside)
        contentStack.addArrangedSubview(continueButton)
    }

    private func renderDenied() {
        contentStack.addArrangedSubview(makeLogoRow(top: 18, bottom: 8))
        contentStack.addArrangedSubview(makeCenteredTitle(L("Accès refusé")))
        contentStack.addArrangedSubview(makeCenteredSubtitle(L("Purio a besoin d'accéder à votre photothèque pour trouver les doublons, les photos similaires, les captures et les photos floues.")))
        contentStack.addArrangedSubview(makeSpacer(8))

        let card = CardView(radius: 18)
        let text = makeCenteredSubtitle(L("Ouvrez les Réglages de l'iPhone, touchez Purio puis Photos, et choisissez « Accès complet ». Vos photos ne quittent jamais votre iPhone."))
        text.textAlignment = .left
        card.addSubview(text)
        NSLayoutConstraint.activate([
            text.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            text.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            text.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            text.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(card)
        contentStack.addArrangedSubview(makeSpacer(4))

        let openButton = ActionButton(style: .primary, title: L("Ouvrir les Réglages"), symbol: "gearshape.fill", height: 54)
        openButton.addAction(UIAction { [weak self] _ in self?.openSettings() }, for: .touchUpInside)
        contentStack.addArrangedSubview(openButton)

        let retryButton = ActionButton(style: .outline, title: L("Réessayer"), height: 50)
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
        AppSettings.shared.hasCompletedOnboarding = true
        PhotoLibraryService.shared.refresh()
        AppRouter.setRoot(TabBarController(), animated: true)
    }
}
