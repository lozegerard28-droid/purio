//
//  SettingsViewController.swift
//  Purio
//
//  Onglet « Réglages » : apparence (thème, accent), langue, haptique, accès
//  aux photos, photos gardées, liste à supprimer, réinitialisation, à propos.
//

import UIKit
import Photos

final class SettingsViewController: UIViewController, ThemeRefreshable {

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private var themeRow: SettingsRowView?
    private var accentRow: SettingsRowView?
    private var languageRow: SettingsRowView?
    private var accessRow: SettingsRowView?
    private var keptRow: SettingsRowView?
    private var deleteRow: SettingsRowView?
    private var resetRow: SettingsRowView?
    private var versionRow: SettingsRowView?
    private var sourceRow: SettingsRowView?
    private let hapticsSwitch = UISwitch()

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupLayout()
        refreshValues()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleSettingsChange), name: .didUpdateAppSettings, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        refreshValues()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Disposition

    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInset.bottom = 92
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 18
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20)
        ])

        let header = UIStackView(arrangedSubviews: [
            UIFactory.titleLabel(L("Réglages")),
            UIFactory.subtitleLabel(L("Personnalisez Purio et gérez vos listes."))
        ])
        header.axis = .vertical
        header.spacing = 2
        contentStack.addArrangedSubview(header)

        // Apparence
        let theme = SettingsRowView(symbol: "paintbrush.fill", title: L("Thème"), showChevron: true)
        theme.addAction(UIAction { [weak self] _ in self?.presentAppearance() }, for: .touchUpInside)
        themeRow = theme

        let accent = SettingsRowView(symbol: "paintpalette.fill", title: L("Couleur d'accent"), showChevron: true)
        accent.addAction(UIAction { [weak self] _ in self?.presentAppearance() }, for: .touchUpInside)
        accentRow = accent

        let language = SettingsRowView(symbol: "globe", title: L("Langue"), showChevron: true)
        language.addAction(UIAction { [weak self] _ in
            ThemeManager.shared.selectionHaptic()
            self?.navigationController?.pushViewController(LanguageSelectionViewController(), animated: true)
        }, for: .touchUpInside)
        languageRow = language

        let hapticsRow = makeHapticsRow()
        contentStack.addArrangedSubview(makeSection(title: L("Apparence"),
                                                    rows: [theme, accent, language, hapticsRow]))

        // Photothèque
        let access = SettingsRowView(symbol: "photo.on.rectangle", title: L("Accès aux photos"), showChevron: true)
        access.addAction(UIAction { [weak self] _ in self?.accessTapped() }, for: .touchUpInside)
        accessRow = access

        let kept = SettingsRowView(symbol: "heart.fill", title: L("Photos gardées"), showChevron: true)
        kept.addAction(UIAction { [weak self] _ in
            ThemeManager.shared.selectionHaptic()
            self?.navigationController?.pushViewController(KeptViewController(), animated: true)
        }, for: .touchUpInside)
        keptRow = kept

        let delete = SettingsRowView(symbol: "trash.fill", tint: .systemRed, title: L("Liste à supprimer"), showChevron: true)
        delete.addAction(UIAction { [weak self] _ in
            ThemeManager.shared.selectionHaptic()
            NotificationCenter.default.post(name: .openDeleteListRequested, object: nil)
            _ = self
        }, for: .touchUpInside)
        deleteRow = delete

        let reset = SettingsRowView(symbol: "arrow.counterclockwise", tint: .systemRed,
                                    title: L("Réinitialiser les choix"), showChevron: false, destructive: true)
        reset.addAction(UIAction { [weak self] _ in self?.resetTapped() }, for: .touchUpInside)
        resetRow = reset

        contentStack.addArrangedSubview(makeSection(title: L("Photothèque"),
                                                    rows: [access, kept, delete, reset]))

        // À propos
        let version = SettingsRowView(symbol: "info.circle.fill", title: L("Version"), showChevron: false)
        versionRow = version

        let source = SettingsRowView(symbol: "chevron.left.slash.chevron.right", title: L("Code source"), showChevron: true)
        source.addAction(UIAction { [weak self] _ in self?.openSource() }, for: .touchUpInside)
        sourceRow = source

        contentStack.addArrangedSubview(makeSection(title: L("À propos"), rows: [version, source]))

        let privacy = UIFactory.captionLabel(L("Purio fonctionne entièrement sur votre iPhone. Vos photos ne quittent jamais l'appareil."))
        privacy.textAlignment = .center
        contentStack.addArrangedSubview(privacy)
    }

    private func makeSection(title: String, rows: [UIView]) -> UIView {
        let container = UIStackView()
        container.axis = .vertical
        container.spacing = 8
        let label = UIFactory.sectionLabel(title)
        container.addArrangedSubview(label)

        let card = CardView(radius: 16)
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 0
        for (index, row) in rows.enumerated() {
            if index > 0 {
                stack.addArrangedSubview(makeSeparator())
            }
            stack.addArrangedSubview(row)
        }
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 2),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -2),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor)
        ])
        container.addArrangedSubview(card)
        return container
    }

    private func makeSeparator() -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let line = UIView()
        line.translatesAutoresizingMaskIntoConstraints = false
        line.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        container.addSubview(line)
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(equalToConstant: 0.7),
            line.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            line.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            line.topAnchor.constraint(equalTo: container.topAnchor),
            line.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        return container
    }

    private func makeHapticsRow() -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let badge = IconBadgeView(symbol: "hand.tap.fill", tint: ThemeManager.shared.accentColor, size: 32)
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = ThemeManager.roundedFont(size: 16, weight: .medium)
        label.textColor = .label
        label.text = L("Retour haptique")
        label.numberOfLines = 0

        hapticsSwitch.translatesAutoresizingMaskIntoConstraints = false
        hapticsSwitch.onTintColor = ThemeManager.shared.accentColor
        hapticsSwitch.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            AppSettings.shared.hapticsEnabled = self.hapticsSwitch.isOn
        }, for: .valueChanged)

        container.addSubview(badge)
        container.addSubview(label)
        container.addSubview(hapticsSwitch)
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
            badge.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            badge.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 10),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            label.topAnchor.constraint(greaterThanOrEqualTo: container.topAnchor, constant: 10),
            label.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -10),
            label.trailingAnchor.constraint(lessThanOrEqualTo: hapticsSwitch.leadingAnchor, constant: -8),
            hapticsSwitch.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            hapticsSwitch.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])
        return container
    }

    // MARK: - Valeurs

    private func refreshValues() {
        themeRow?.setValue(ThemeManager.shared.mode.label)
        accentRow?.setValue(AppSettings.shared.accentChoice.label)

        let stored = AppLanguage.stored
        if stored == .system {
            languageRow?.setValue(LF("Système (%@)", AppLanguage.system.resolved.nativeName))
        } else {
            languageRow?.setValue(stored.nativeName)
        }

        hapticsSwitch.isOn = AppSettings.shared.hapticsEnabled
        hapticsSwitch.onTintColor = ThemeManager.shared.accentColor

        let status = PhotoLibraryService.shared.status
        let statusText: String
        switch status {
        case .authorized: statusText = L("Accès complet")
        case .limited: statusText = L("Accès limité")
        case .denied, .restricted: statusText = L("Accès refusé")
        case .notDetermined: statusText = L("Non demandé")
        @unknown default: statusText = "—"
        }
        accessRow?.setValue(statusText)

        keptRow?.setValue(LCount("%d photo", "%d photos", LibraryStore.shared.keptCount))
        deleteRow?.setValue(LCount("%d élément", "%d éléments", LibraryStore.shared.pendingCount))

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        versionRow?.setValue("\(version) (\(build))")
        versionRow?.accessibilityValue = "\(version) (\(build))"
    }

    // MARK: - Actions

    private func presentAppearance() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        present(ThemeSelectionViewController(), animated: true)
    }

    private func accessTapped() {
        ThemeManager.shared.selectionHaptic()
        let status = PhotoLibraryService.shared.status
        switch status {
        case .authorized:
            Toast.show(L("L'accès complet aux photos est activé."), in: view)
        case .limited, .denied, .restricted:
            openSystemSettings()
        case .notDetermined:
            PhotoLibraryService.shared.requestAccess { [weak self] newStatus in
                self?.refreshValues()
                if PhotoLibraryService.isAuthorizedOrLimited(newStatus) {
                    PhotoLibraryService.shared.refresh()
                }
            }
        @unknown default:
            break
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func resetTapped() {
        ThemeManager.shared.selectionHaptic()
        let alert = UIAlertController(title: L("Réinitialiser les choix ?"),
                                      message: L("Les photos gardées et la liste à supprimer seront vidées. Aucune photo n'est supprimée."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Annuler"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Réinitialiser"), style: .destructive) { [weak self] _ in
            LibraryStore.shared.resetAll()
            ThemeManager.shared.notificationHaptic(.success)
            self?.refreshValues()
            if let view = self?.view {
                Toast.show(L("Choix réinitialisés"), in: view)
            }
        })
        present(alert, animated: true)
    }

    private func openSource() {
        ThemeManager.shared.selectionHaptic()
        if let url = URL(string: "https://github.com/lozegerard28-droid/purio") {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        themeRow?.applyTheme()
        accentRow?.applyTheme()
        languageRow?.applyTheme()
        accessRow?.applyTheme()
        keptRow?.applyTheme()
        deleteRow?.applyTheme()
        resetRow?.applyTheme()
        versionRow?.applyTheme()
        sourceRow?.applyTheme()
        hapticsSwitch.onTintColor = ThemeManager.shared.accentColor
        // La pastille du switch (badge) n'est pas référencée : recréer la couleur au prochain chargement.
        refreshValues()
    }

    @objc private func handleChange() {
        refreshValues()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}

// MARK: - Ligne de réglage

final class SettingsRowView: UIControl {

    private let badge: IconBadgeView?
    private let titleLabel = UILabel()
    private let valueLabel = UILabel()
    private let chevron = UIImageView()
    private let badgeTint: UIColor
    private let destructive: Bool

    init(symbol: String?, tint: UIColor = ThemeManager.shared.accentColor, title: String,
         value: String? = nil, showChevron: Bool = true, destructive: Bool = false) {
        self.badgeTint = tint
        self.destructive = destructive
        if let symbol = symbol {
            self.badge = IconBadgeView(symbol: symbol, tint: destructive ? .systemRed : tint, size: 32)
        } else {
            self.badge = nil
        }
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedFont(size: 16, weight: .medium)
        titleLabel.textColor = destructive ? ThemeManager.shared.destructiveColor : .label
        titleLabel.text = title
        titleLabel.numberOfLines = 0
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        titleLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = .preferredFont(forTextStyle: .footnote)
        valueLabel.textColor = .secondaryLabel
        valueLabel.textAlignment = .right
        valueLabel.numberOfLines = 1
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.7
        valueLabel.setContentHuggingPriority(.required, for: .horizontal)
        valueLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        valueLabel.text = value

        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.image = UIImage(systemName: "chevron.right",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.isHidden = !showChevron
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        addSubview(titleLabel)
        addSubview(valueLabel)
        addSubview(chevron)
        if let badge = badge {
            addSubview(badge)
        }

        var constraints: [NSLayoutConstraint] = [
            heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 10),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
        ]

        if let badge = badge {
            constraints.append(contentsOf: [
                badge.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
                badge.centerYAnchor.constraint(equalTo: centerYAnchor),
                titleLabel.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 10)
            ])
        } else {
            constraints.append(titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14))
        }

        if showChevron {
            constraints.append(valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8))
        } else {
            constraints.append(valueLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14))
        }

        NSLayoutConstraint.activate(constraints)

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        accessibilityValue = value
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setValue(_ text: String?) {
        valueLabel.text = text
        accessibilityValue = text
    }

    func applyTheme() {
        badge?.setTint(destructive ? .systemRed : badgeTint)
        titleLabel.textColor = destructive ? ThemeManager.shared.destructiveColor : .label
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.75 : 1.0 }
    }
}
