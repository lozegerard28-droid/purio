//
//  DailyTriageViewController.swift
//  Purio
//
//  Page « Aujourd'hui, avant » : proposée au démarrage tant que le tri du jour
//  n'a pas été fait, et accessible depuis l'Accueil et les Réglages.
//  Le bouton principal lance le balayage des photos du jour et du mois actuels
//  prises lors des années précédentes.
//

import UIKit

final class DailyTriageViewController: UIViewController, ThemeRefreshable {

    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let closeButton = UIButton(type: .system)

    private let countCard = CardView(radius: 24)
    private let countBadge = IconBadgeView(symbol: "photo.stack.fill", tint: ThemeManager.shared.accentColor, size: 50)
    private let countTitle = UILabel()
    private let countDetail = UILabel()
    private let datePill = PillTagView(symbol: "calendar", text: "")
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()

    private let primaryButton = ActionButton(style: .primary,
                                             title: L("Trier les photos d'aujourd'hui, avant"),
                                             symbol: "hand.draw.fill",
                                             height: 56)
    private let laterButton = ActionButton(style: .outline, title: L("Plus tard"), height: 50)

    private var items: [MediaItem] = []
    private var refreshObserver: NSObjectProtocol?

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        modalPresentationStyle = .fullScreen
        setupLayout()
        refreshContent()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleSettingsChange), name: .didUpdateAppSettings, object: nil)
        refreshObserver = center.addObserver(forName: .didChangeLanguage, object: nil, queue: .main) { [weak self] _ in
            self?.reloadTexts()
        }

        if !PhotoLibraryService.shared.isLoaded && !PhotoLibraryService.shared.isLoading {
            PhotoLibraryService.shared.refresh { [weak self] in
                self?.refreshContent()
            }
        }
    }

    deinit {
        if let observer = refreshObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshContent()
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
        contentStack.alignment = .fill
        contentStack.spacing = 14
        scrollView.addSubview(contentStack)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = ThemeManager.shared.fillColor
        closeButton.layer.cornerRadius = 19
        closeButton.layer.cornerCurve = .continuous
        closeButton.tintColor = .secondaryLabel
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)),
                             for: .normal)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.laterTapped() }, for: .touchUpInside)
        view.addSubview(closeButton)

        let contentFullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -48)
        contentFullWidth.priority = UILayoutPriority(750)
        contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680).isActive = true
        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 44),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 24),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -24),

            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            closeButton.widthAnchor.constraint(equalToConstant: 38),
            closeButton.heightAnchor.constraint(equalToConstant: 38)
        ])

        // Pastille logo / calendrier
        let tile = AppIconTileView(size: 88, image: PurioAssets.logo, symbol: "calendar.badge.clock")
        contentStack.addArrangedSubview(centered(tile))
        contentStack.setCustomSpacing(18, after: contentStack.arrangedSubviews.last!)

        // Pastille de date
        datePill.setText(DailyReminderManager.todayDateText())
        contentStack.addArrangedSubview(centered(datePill))
        contentStack.setCustomSpacing(12, after: contentStack.arrangedSubviews.last!)

        titleLabel.font = ThemeManager.roundedScaledFont(size: 32, weight: .bold, textStyle: .largeTitle)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.text = L("Aujourd'hui, avant")
        contentStack.addArrangedSubview(titleLabel)

        messageLabel.font = .preferredFont(forTextStyle: .subheadline)
        messageLabel.adjustsFontForContentSizeCategory = true
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.text = LF("Le %@, les années d'avant : un petit tri, un grand plaisir.", DailyReminderManager.todayDateText())
        contentStack.addArrangedSubview(messageLabel)
        contentStack.setCustomSpacing(20, after: messageLabel)

        // Carte du nombre de photos
        countBadge.setContentHuggingPriority(.required, for: .horizontal)
        countTitle.translatesAutoresizingMaskIntoConstraints = false
        countTitle.font = ThemeManager.roundedScaledFont(size: 16, weight: .semibold, textStyle: .headline)
        countTitle.adjustsFontForContentSizeCategory = true
        countTitle.textColor = .label
        countTitle.numberOfLines = 0
        countDetail.translatesAutoresizingMaskIntoConstraints = false
        countDetail.font = .preferredFont(forTextStyle: .footnote)
        countDetail.textColor = .secondaryLabel
        countDetail.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [countTitle, countDetail])
        textStack.axis = .vertical
        textStack.spacing = 2
        let row = UIStackView(arrangedSubviews: [countBadge, textStack])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 14
        countCard.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: countCard.topAnchor, constant: 18),
            row.bottomAnchor.constraint(equalTo: countCard.bottomAnchor, constant: -18),
            row.leadingAnchor.constraint(equalTo: countCard.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: countCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(countCard)
        contentStack.setCustomSpacing(22, after: countCard)

        primaryButton.addAction(UIAction { [weak self] _ in self?.primaryTapped() }, for: .touchUpInside)
        contentStack.addArrangedSubview(primaryButton)

        laterButton.addAction(UIAction { [weak self] _ in self?.laterTapped() }, for: .touchUpInside)
        contentStack.addArrangedSubview(laterButton)

        let footer = UIFactory.captionLabel(L("Tout se passe sur votre iPhone. Aucune photo n'est envoyée."))
        footer.textAlignment = .center
        contentStack.addArrangedSubview(footer)
        contentStack.setCustomSpacing(18, after: laterButton)
    }

    // MARK: - Contenu

    private func reloadTexts() {
        refreshContent()
    }

    /// Centre une vue dans un conteneur pleine largeur.
    private func centered(_ child: UIView) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        child.translatesAutoresizingMaskIntoConstraints = false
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

    private func refreshContent() {
        let service = PhotoLibraryService.shared
        items = DailyReminderManager.todayItems()
        let today = DailyReminderManager.todayDateText()
        // La date et les textes sont rafraîchis à chaque passage (minuit, langue).
        datePill.setText(today)
        titleLabel.text = L("Aujourd'hui, avant")
        messageLabel.text = LF("Le %@, les années d'avant : un petit tri, un grand plaisir.", today)
        let accent = ThemeManager.shared.accentColor
        countBadge.setTint(accent)

        if !service.isLoaded {
            countBadge.setTint(accent)
            countTitle.text = L("Chargement de la photothèque…")
            countDetail.text = nil
            countDetail.isHidden = true
            primaryButton.isEnabled = false
            return
        }

        if items.isEmpty {
            countTitle.text = LF("Aucune photo du %@, les années précédentes.", today)
            countDetail.text = L("C'est fait pour aujourd'hui")
            countDetail.isHidden = false
            primaryButton.setTitleText(L("Continuer"))
            primaryButton.setSymbol("checkmark")
            primaryButton.isEnabled = true
        } else {
            let bytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
            countTitle.text = items.count == 1
                ? LF("%d photo du %@, les années précédentes", 1, today)
                : LF("%d photos du %@, les années précédentes", items.count, today)
            countDetail.text = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
            countDetail.isHidden = false
            primaryButton.setTitleText(L("Trier les photos d'aujourd'hui, avant"))
            primaryButton.setSymbol("hand.draw.fill")
            primaryButton.isEnabled = true
        }
    }

    // MARK: - Actions

    private func primaryTapped() {
        guard PhotoLibraryService.shared.isLoaded else { return }
        ThemeManager.shared.selectionHaptic()
        if items.isEmpty {
            AppSettings.shared.markTriagedToday()
            dismiss(animated: true)
            return
        }
        let today = DailyReminderManager.todayDateText()
        let controller = SwipeViewController(items: items,
                                             mode: .normal,
                                             sessionTitle: LF("%@ · années précédentes", today),
                                             onFinish: { [weak self] in
            AppSettings.shared.markTriagedToday()
            ThemeManager.shared.notificationHaptic(.success)
            self?.refreshContent()
        })
        controller.onDismiss = { [weak self] in
            self?.dismiss(animated: true)
        }
        present(controller, animated: true)
    }

    private func laterTapped() {
        ThemeManager.shared.selectionHaptic()
        dismiss(animated: true)
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        view.backgroundColor = ThemeManager.shared.backgroundColor
        glowView.applyTheme()
        closeButton.backgroundColor = ThemeManager.shared.fillColor
        refreshContent()
        primaryButton.applyStyle()
        laterButton.applyStyle()
    }

    @objc private func handleChange() {
        refreshContent()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}
