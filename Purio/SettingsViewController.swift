//
//  SettingsViewController.swift
//  Purio
//
//  Onglet « Réglages » : tri du jour et rappel quotidien, apparence (thème,
//  accent), langue, haptique, accès aux photos, photos gardées, liste à
//  supprimer, réinitialisation, à propos.
//

import UIKit
import Photos

final class SettingsViewController: UIViewController, ThemeRefreshable {

    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private var dailyRow: SettingsRowView?
    private var timeRow: SettingsRowView?
    private var themeRow: SettingsRowView?
    private var accentRow: SettingsRowView?
    private var languageRow: SettingsRowView?
    private var accessRow: SettingsRowView?
    private var keptRow: SettingsRowView?
    private var deleteRow: SettingsRowView?
    private var resetRow: SettingsRowView?
    private var versionRow: SettingsRowView?
    private var sourceRow: SettingsRowView?
    private var tutorialRow: SettingsRowView?
    private var whatsNewRow: SettingsRowView?
    private let hapticsSwitch = UISwitch()
    private let reminderSwitch = UISwitch()
    private var hapticsBadge: IconBadgeView?
    private var reminderBadge: IconBadgeView?
    private var isUpdatingSwitch = false

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupLayout()
        refreshValues()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: .dailyTriageDidChange, object: nil)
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
        view.addSubview(glowView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInset.bottom = 104
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 18
        scrollView.addSubview(contentStack)

        let contentFullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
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

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20)
        ])

        let header = UIStackView(arrangedSubviews: [
            UIFactory.titleLabel(L("Réglages")),
            UIFactory.subtitleLabel(L("Personnalisez Purio et gérez vos listes."))
        ])
        header.axis = .vertical
        header.spacing = 2
        contentStack.addArrangedSubview(header)
        contentStack.setCustomSpacing(20, after: header)

        // MARK: Tri du jour et rappel
        let daily = SettingsRowView(symbol: "calendar.badge.clock", title: L("Trier les photos du jour"), showChevron: true)
        daily.addAction(UIAction { [weak self] _ in self?.openDailyTriage() }, for: .touchUpInside)
        dailyRow = daily

        let reminderRow = makeSwitchRow(title: L("Rappel quotidien"),
                                        symbol: "bell.badge.fill",
                                        toggle: reminderSwitch)
        reminderSwitch.addAction(UIAction { [weak self] _ in self?.reminderSwitchChanged() }, for: .valueChanged)
        reminderBadge = reminderRow.badge

        let time = SettingsRowView(symbol: "clock.fill", title: L("Heure du rappel"), showChevron: true)
        time.addAction(UIAction { [weak self] _ in self?.presentTimePicker() }, for: .touchUpInside)
        timeRow = time

        contentStack.addArrangedSubview(makeSection(title: L("Rappels"), rows: [daily, reminderRow.view, time]))

        let reminderNote = UIFactory.captionLabel(L("Une notification par jour pour trier les photos du jour, les années d'avant."))
        reminderNote.textAlignment = .center
        contentStack.setCustomSpacing(8, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(reminderNote)

        // MARK: Apparence
        let theme = SettingsRowView(symbol: "paintbrush.fill", title: L("Thème"), showChevron: true)
        theme.addAction(UIAction { [weak self] _ in self?.presentAppearance() }, for: .touchUpInside)
        themeRow = theme

        let accent = SettingsRowView(symbol: "paintpalette.fill", title: L("Fond fluide"), showChevron: true)
        accent.addAction(UIAction { [weak self] _ in self?.presentAppearance() }, for: .touchUpInside)
        accentRow = accent

        let language = SettingsRowView(symbol: "globe", title: L("Langue"), showChevron: true)
        language.addAction(UIAction { [weak self] _ in
            ThemeManager.shared.selectionHaptic()
            self?.navigationController?.pushViewController(LanguageSelectionViewController(), animated: true)
        }, for: .touchUpInside)
        languageRow = language

        let haptics = makeSwitchRow(title: L("Retour haptique"), symbol: "hand.tap.fill", toggle: hapticsSwitch)
        hapticsSwitch.addAction(UIAction { [weak self] _ in
            guard let self = self, !self.isUpdatingSwitch else { return }
            AppSettings.shared.hapticsEnabled = self.hapticsSwitch.isOn
        }, for: .valueChanged)
        hapticsBadge = haptics.badge

        contentStack.addArrangedSubview(makeSection(title: L("Apparence"), rows: [theme, accent, language, haptics.view]))

        // MARK: Photothèque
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

        // MARK: À propos
        let whatsNew = SettingsRowView(symbol: "sparkles", title: L("Quoi de neuf"), showChevron: true)
        whatsNew.addAction(UIAction { [weak self] _ in self?.presentWhatsNew() }, for: .touchUpInside)
        whatsNewRow = whatsNew

        let tutorial = SettingsRowView(symbol: "questionmark.circle.fill", title: L("Revoir le tutoriel"), showChevron: true)
        tutorial.addAction(UIAction { [weak self] _ in self?.presentTutorial() }, for: .touchUpInside)
        tutorialRow = tutorial

        let version = SettingsRowView(symbol: "info.circle.fill", title: L("Version"), showChevron: false)
        versionRow = version

        let source = SettingsRowView(symbol: "chevron.left.slash.chevron.right", title: L("Code source"), showChevron: true)
        source.addAction(UIAction { [weak self] _ in self?.openSource() }, for: .touchUpInside)
        sourceRow = source

        contentStack.addArrangedSubview(makeSection(title: L("À propos"), rows: [whatsNew, tutorial, version, source]))

        let privacy = UIFactory.captionLabel(L("Purio fonctionne entièrement sur votre iPhone. Vos photos ne quittent jamais l'appareil."))
        privacy.textAlignment = .center
        contentStack.addArrangedSubview(privacy)
    }

    private func makeSection(title: String, rows: [UIView]) -> UIView {
        let container = UIStackView()
        container.translatesAutoresizingMaskIntoConstraints = false
        container.axis = .vertical
        container.spacing = 8
        let label = UIFactory.eyebrowLabel(title.uppercased())
        container.addArrangedSubview(label)

        let card = CardView(radius: 22)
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
        line.backgroundColor = UIColor.separator.withAlphaComponent(0.26)
        container.addSubview(line)
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(equalToConstant: 0.7),
            line.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            line.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            line.topAnchor.constraint(equalTo: container.topAnchor),
            line.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        return container
    }

    private func makeSwitchRow(title: String, symbol: String, toggle: UISwitch) -> (view: UIView, badge: IconBadgeView) {
        let badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 34)
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = ThemeManager.roundedScaledFont(size: 16, weight: .medium, textStyle: .body)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .label
        label.text = title
        label.numberOfLines = 0
        label.setContentCompressionResistancePriority(.required, for: .vertical)

        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.onTintColor = ThemeManager.shared.accentColor
        toggle.setContentHuggingPriority(.required, for: .horizontal)
        toggle.setContentCompressionResistancePriority(.required, for: .horizontal)

        let container = UIStackView(arrangedSubviews: [badge, label, toggle])
        container.translatesAutoresizingMaskIntoConstraints = false
        container.axis = .horizontal
        container.alignment = .center
        container.spacing = 12
        container.isLayoutMarginsRelativeArrangement = true
        container.layoutMargins = UIEdgeInsets(top: 13, left: 16, bottom: 13, right: 16)
        container.heightAnchor.constraint(greaterThanOrEqualToConstant: 60).isActive = true
        return (container as UIView, badge)
    }

    // MARK: - Valeurs

    private func refreshValues() {
        dailyRow?.setValue(AppSettings.shared.hasTriagedToday ? L("Fait aujourd'hui") : L("À faire aujourd'hui"))
        timeRow?.setValue(AppSettings.shared.dailyReminderTimeText)
        reminderSwitch.isOn = AppSettings.shared.dailyReminderEnabled
        reminderSwitch.onTintColor = ThemeManager.shared.accentColor
        reminderBadge?.setTint(ThemeManager.shared.accentColor)
        timeRow?.alpha = AppSettings.shared.dailyReminderEnabled ? 1.0 : 0.55

        themeRow?.setValue(ThemeManager.shared.mode.label)
        accentRow?.setValue(AppSettings.shared.fluidSummary)

        let stored = AppLanguage.stored
        if stored == .system {
            languageRow?.setValue(LF("Système (%@)", AppLanguage.system.resolved.nativeName))
        } else {
            languageRow?.setValue(stored.nativeName)
        }

        isUpdatingSwitch = true
        hapticsSwitch.isOn = AppSettings.shared.hapticsEnabled
        hapticsSwitch.onTintColor = ThemeManager.shared.accentColor
        isUpdatingSwitch = false
        hapticsBadge?.setTint(ThemeManager.shared.accentColor)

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

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        versionRow?.setValue("\(version) (\(build))")
        versionRow?.accessibilityValue = "\(version) (\(build))"
    }

    // MARK: - Actions

    private func openDailyTriage() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        let controller = DailyTriageViewController()
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    private func reminderSwitchChanged() {
        guard !isUpdatingSwitch else { return }
        ThemeManager.shared.selectionHaptic()
        if reminderSwitch.isOn {
            DailyReminderManager.shared.requestAuthorizationIfNeeded { [weak self] granted in
                guard let self = self else { return }
                if granted {
                    AppSettings.shared.dailyReminderEnabled = true
                    DailyReminderManager.shared.syncSchedule()
                } else {
                    AppSettings.shared.dailyReminderEnabled = false
                    DailyReminderManager.shared.cancelSchedule()
                    self.reminderSwitch.setOn(false, animated: true)
                    self.showNotificationsDeniedAlert()
                }
                self.refreshValues()
            }
        } else {
            AppSettings.shared.dailyReminderEnabled = false
            DailyReminderManager.shared.cancelSchedule()
            refreshValues()
        }
    }

    private func showNotificationsDeniedAlert() {
        let alert = UIAlertController(title: L("Notifications désactivées"),
                                      message: L("Autorisez les notifications dans les Réglages de l'iPhone pour recevoir le rappel quotidien."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Annuler"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Ouvrir les Réglages"), style: .default) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        })
        present(alert, animated: true)
    }

    private func presentTimePicker() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        let picker = ReminderTimePickerViewController(hour: AppSettings.shared.dailyReminderHour,
                                                      minute: AppSettings.shared.dailyReminderMinute) { [weak self] hour, minute in
            AppSettings.shared.dailyReminderHour = hour
            AppSettings.shared.dailyReminderMinute = minute
            DailyReminderManager.shared.syncSchedule()
            self?.refreshValues()
        }
        present(picker, animated: true)
    }

    private func presentAppearance() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        present(ThemeSelectionViewController(), animated: true)
    }

    private func presentTutorial() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        let controller = TutorialViewController()
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    private func presentWhatsNew() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        WhatsNew.presentLatest(from: self)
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
            // « Réinitialiser les choix » remet aussi le tri du jour à faire et
            // relance l'analyse si elle n'est plus à jour pour la photothèque.
            AppSettings.shared.resetDailyTriageState()
            AnalysisCenter.shared.restartIfNeeded()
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
        glowView.applyTheme()
        dailyRow?.applyTheme()
        timeRow?.applyTheme()
        themeRow?.applyTheme()
        accentRow?.applyTheme()
        languageRow?.applyTheme()
        accessRow?.applyTheme()
        keptRow?.applyTheme()
        deleteRow?.applyTheme()
        resetRow?.applyTheme()
        versionRow?.applyTheme()
        sourceRow?.applyTheme()
        tutorialRow?.applyTheme()
        whatsNewRow?.applyTheme()
        hapticsSwitch.onTintColor = ThemeManager.shared.accentColor
        reminderSwitch.onTintColor = ThemeManager.shared.accentColor
        hapticsBadge?.setTint(ThemeManager.shared.accentColor)
        reminderBadge?.setTint(ThemeManager.shared.accentColor)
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
            self.badge = IconBadgeView(symbol: symbol, tint: destructive ? .systemRed : tint, size: 34)
        } else {
            self.badge = nil
        }
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 16, weight: .medium, textStyle: .body)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = destructive ? ThemeManager.shared.destructiveColor : .label
        titleLabel.text = title
        titleLabel.numberOfLines = 0
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        titleLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = .preferredFont(forTextStyle: .footnote)
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.textColor = .secondaryLabel
        valueLabel.textAlignment = .right
        valueLabel.numberOfLines = 2
        valueLabel.lineBreakMode = .byWordWrapping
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
            heightAnchor.constraint(greaterThanOrEqualToConstant: 58),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 12),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -12),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            valueLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 10),
            valueLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
        ]

        if let badge = badge {
            constraints.append(contentsOf: [
                badge.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
                badge.centerYAnchor.constraint(equalTo: centerYAnchor),
                titleLabel.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 12)
            ])
        } else {
            constraints.append(titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16))
        }

        if showChevron {
            constraints.append(chevron.widthAnchor.constraint(equalToConstant: 10))
            constraints.append(valueLabel.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -8))
        } else {
            constraints.append(valueLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16))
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
        didSet {
            guard ThemeManager.shared.animationsEnabled else {
                alpha = isHighlighted ? 0.75 : 1.0
                return
            }
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.alpha = self.isHighlighted ? 0.72 : 1.0
            }
        }
    }
}

// MARK: - Feuille : heure du rappel

final class ReminderTimePickerViewController: UIViewController {

    private let hour: Int
    private let minute: Int
    private let onValidate: (Int, Int) -> Void
    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private let datePicker = UIDatePicker()
    private let validateButton = ActionButton(style: .primary, title: L("Valider"), height: 50)

    init(hour: Int, minute: Int, onValidate: @escaping (Int, Int) -> Void) {
        self.hour = hour
        self.minute = minute
        self.onValidate = onValidate
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 28
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 22, weight: .bold, textStyle: .title2)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = L("Heure du rappel")
        titleLabel.numberOfLines = 0
        view.addSubview(titleLabel)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = ThemeManager.shared.fillColor
        closeButton.layer.cornerRadius = 17
        closeButton.tintColor = .secondaryLabel
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)),
                             for: .normal)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        view.addSubview(closeButton)

        datePicker.translatesAutoresizingMaskIntoConstraints = false
        datePicker.datePickerMode = .time
        datePicker.preferredDatePickerStyle = .wheels
        datePicker.locale = Localizer.shared.locale
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        if let date = Calendar.current.date(from: comps) {
            datePicker.date = date
        }
        view.addSubview(datePicker)

        validateButton.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            ThemeManager.shared.selectionHaptic()
            let picked = Calendar.current.dateComponents([.hour, .minute], from: self.datePicker.date)
            let h = picked.hour ?? self.hour
            let m = picked.minute ?? self.minute
            self.dismiss(animated: true) {
                self.onValidate(h, m)
            }
        }, for: .touchUpInside)
        view.addSubview(validateButton)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: closeButton.leadingAnchor, constant: -12),

            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 34),
            closeButton.heightAnchor.constraint(equalToConstant: 34),

            datePicker.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            datePicker.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            datePicker.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            datePicker.heightAnchor.constraint(equalToConstant: 180),

            validateButton.topAnchor.constraint(equalTo: datePicker.bottomAnchor, constant: 8),
            validateButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            validateButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            validateButton.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12)
        ])
    }
}
