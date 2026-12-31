//
//  SwipeSetupViewController.swift
//  Purio
//
//  Onglet « Balayage » : page dédiée pour lancer le tri façon Tinder sur
//  tout (aléatoire), les photos, les vidéos, les captures, les Live, ou par
//  mois, par jour (toutes années) et par plage de jours (toutes années).
//

import UIKit

final class SwipeSetupViewController: UIViewController, ThemeRefreshable {

    private enum Period: CaseIterable {
        case random
        case month
        case sameDay
        case range

        var title: String {
            switch self {
            case .random: return L("Aléatoire")
            case .month: return L("Par mois")
            case .sameDay: return L("Même jour")
            case .range: return L("Plage")
            }
        }

        var symbol: String {
            switch self {
            case .random: return "shuffle"
            case .month: return "calendar"
            case .sameDay: return "sun.max"
            case .range: return "arrow.left.and.right"
            }
        }
    }

    private var mediaFilter: MediaFilter = .all
    private var period: Period = .random
    private var selectedMonth: PhotoAnalyzer.MonthInfo?
    private var startDay: DayMonth
    private var endDay: DayMonth

    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var mediaChips: [MediaFilter: ChipButton] = [:]
    private var periodTiles: [Period: PeriodTile] = [:]
    private let periodDetailStack = UIStackView()
    private var monthRow: PickerRow?
    private var sameDayRow: PickerRow?
    private var rangeStartRow: PickerRow?
    private var rangeEndRow: PickerRow?

    private let previewCard = GradientCardView(radius: 24)
    private let previewBadge = IconBadgeView(symbol: "square.grid.2x2.fill", tint: .white, background: UIColor.white.withAlphaComponent(0.22), size: 44)

    /// Couleur de premier plan lisible sur la carte en dégradé d'accent.
    private func accentOnCard(_ alpha: CGFloat = 1) -> UIColor {
        ThemeManager.shared.accentForegroundColor.withAlphaComponent(alpha)
    }

    private func refreshPreviewColors() {
        previewTitle.textColor = accentOnCard()
        previewDetail.textColor = accentOnCard(0.88)
        let badgeTint = accentOnCard()
        previewBadge.setTint(badgeTint, background: badgeTint.withAlphaComponent(0.18))
    }
    private let previewTitle = UILabel()
    private let previewDetail = UILabel()
    private let startButton = ActionButton(style: .primary, title: L("Commencer le balayage"),
                                           symbol: "hand.draw.fill", height: 56)
    private let emptyHint = UILabel()

    // MARK: - Init

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        let comps = Calendar.current.dateComponents([.day, .month], from: Date())
        let today = DayMonth.clamped(day: comps.day ?? 1, month: comps.month ?? 1)
        self.startDay = today
        self.endDay = today
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupLayout()
        refreshAll()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleSettingsChange), name: .didUpdateAppSettings, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        refreshAll()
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
        contentStack.spacing = 14
        scrollView.addSubview(contentStack)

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
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20)
        ])

        let header = UIStackView(arrangedSubviews: [
            UIFactory.titleLabel(L("Balayage")),
            UIFactory.subtitleLabel(L("Glissez à droite pour garder, à gauche pour supprimer."))
        ])
        header.axis = .vertical
        header.spacing = 2
        contentStack.addArrangedSubview(header)
        contentStack.setCustomSpacing(18, after: header)

        // Que trier ?
        var mediaButtons: [UIButton] = []
        for filter in MediaFilter.allCases {
            let chip = ChipButton(title: filter.title, symbol: filter.symbol)
            chip.isSelected = filter == mediaFilter
            chip.addAction(UIAction { [weak self] _ in self?.selectMedia(filter) }, for: .touchUpInside)
            mediaChips[filter] = chip
            mediaButtons.append(chip)
        }
        contentStack.addArrangedSubview(makeCard(title: L("Que voulez-vous trier ?"), content: makeChipScroll(mediaButtons)))

        // Période : grille de tuiles
        let periodCard = CardView(radius: 22)
        let periodStack = UIStackView()
        periodStack.translatesAutoresizingMaskIntoConstraints = false
        periodStack.axis = .vertical
        periodStack.spacing = 12
        let periodTitle = UILabel()
        periodTitle.font = ThemeManager.roundedScaledFont(size: 17, weight: .bold, textStyle: .headline)
        periodTitle.adjustsFontForContentSizeCategory = true
        periodTitle.textColor = .label
        periodTitle.numberOfLines = 0
        periodTitle.text = L("Période")
        periodStack.addArrangedSubview(periodTitle)

        let periods = Period.allCases
        let rows = UIStackView()
        rows.axis = .vertical
        rows.spacing = 10
        var index = 0
        while index < periods.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 10
            row.distribution = .fillEqually
            row.alignment = .fill
            for offset in 0..<2 {
                if index + offset < periods.count {
                    let value = periods[index + offset]
                    let tile = PeriodTile(title: value.title, symbol: value.symbol)
                    tile.isSelected = value == period
                    tile.addAction(UIAction { [weak self] _ in self?.selectPeriod(value) }, for: .touchUpInside)
                    periodTiles[value] = tile
                    row.addArrangedSubview(tile)
                }
            }
            rows.addArrangedSubview(row)
            index += 2
        }
        periodStack.addArrangedSubview(rows)

        periodDetailStack.axis = .vertical
        periodDetailStack.spacing = 10
        periodStack.addArrangedSubview(periodDetailStack)

        periodCard.addSubview(periodStack)
        NSLayoutConstraint.activate([
            periodStack.topAnchor.constraint(equalTo: periodCard.topAnchor, constant: 16),
            periodStack.bottomAnchor.constraint(equalTo: periodCard.bottomAnchor, constant: -16),
            periodStack.leadingAnchor.constraint(equalTo: periodCard.leadingAnchor, constant: 16),
            periodStack.trailingAnchor.constraint(equalTo: periodCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(periodCard)

        // Aperçu en dégradé
        previewTitle.font = ThemeManager.roundedScaledFont(size: 19, weight: .bold, textStyle: .headline)
        previewTitle.adjustsFontForContentSizeCategory = true
        previewTitle.numberOfLines = 0
        previewDetail.font = .preferredFont(forTextStyle: .footnote)
        previewDetail.adjustsFontForContentSizeCategory = true
        previewDetail.numberOfLines = 0
        refreshPreviewColors()
        let previewText = UIStackView(arrangedSubviews: [previewTitle, previewDetail])
        previewText.axis = .vertical
        previewText.spacing = 2
        let previewRow = UIStackView(arrangedSubviews: [previewBadge, previewText])
        previewRow.translatesAutoresizingMaskIntoConstraints = false
        previewRow.axis = .horizontal
        previewRow.alignment = .center
        previewRow.spacing = 12
        previewCard.addSubview(previewRow)
        NSLayoutConstraint.activate([
            previewRow.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 16),
            previewRow.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -16),
            previewRow.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 16),
            previewRow.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(previewCard)

        startButton.addAction(UIAction { [weak self] _ in self?.startTapped() }, for: .touchUpInside)
        contentStack.addArrangedSubview(startButton)

        emptyHint.font = .preferredFont(forTextStyle: .footnote)
        emptyHint.textColor = .secondaryLabel
        emptyHint.numberOfLines = 0
        emptyHint.textAlignment = .center
        emptyHint.text = L("Aucun élément ne correspond à ces filtres.")
        emptyHint.isHidden = true
        contentStack.addArrangedSubview(emptyHint)
    }

    private func makeChipScroll(_ chips: [UIButton]) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.alwaysBounceHorizontal = true
        let stack = UIStackView(arrangedSubviews: chips)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.spacing = 8
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            scroll.heightAnchor.constraint(equalToConstant: 44)
        ])
        return scroll
    }

    private func makeCard(title: String, content: UIView) -> UIView {
        let card = CardView(radius: 22)
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 12
        let label = UILabel()
        label.font = ThemeManager.roundedScaledFont(size: 17, weight: .bold, textStyle: .headline)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .label
        label.numberOfLines = 0
        label.text = title
        stack.addArrangedSubview(label)
        stack.addArrangedSubview(content)
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        return card
    }

    // MARK: - Sélections

    private func selectMedia(_ filter: MediaFilter) {
        ThemeManager.shared.selectionHaptic()
        mediaFilter = filter
        for (key, chip) in mediaChips {
            chip.isSelected = key == filter
            chip.refreshStyle()
        }
        refreshPeriodDetail()
        updatePreview()
    }

    private func selectPeriod(_ value: Period) {
        ThemeManager.shared.selectionHaptic()
        period = value
        for (key, tile) in periodTiles {
            tile.isSelected = key == value
        }
        refreshPeriodDetail()
        updatePreview()
    }

    private func refreshPeriodDetail() {
        periodDetailStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        monthRow = nil
        sameDayRow = nil
        rangeStartRow = nil
        rangeEndRow = nil

        func addRow(_ row: PickerRow, action: @escaping () -> Void) {
            row.addAction(UIAction { _ in action() }, for: .touchUpInside)
            periodDetailStack.addArrangedSubview(row)
        }

        switch period {
        case .random:
            break
        case .month:
            let row = PickerRow(title: L("Mois"), value: selectedMonthText() ?? L("Choisir un mois"))
            addRow(row) { [weak self] in self?.chooseMonth() }
            monthRow = row
        case .sameDay:
            let row = PickerRow(title: L("Jour"), value: startDay.text)
            addRow(row) { [weak self] in self?.chooseSameDay() }
            sameDayRow = row
            let hint = UIFactory.captionLabel(L("Toutes les années : par exemple le 1er mai 2026, 2025, 2024…"))
            periodDetailStack.addArrangedSubview(hint)
        case .range:
            let first = PickerRow(title: L("Du"), value: startDay.text)
            let second = PickerRow(title: L("Au"), value: endDay.text)
            addRow(first) { [weak self] in self?.chooseRange() }
            addRow(second) { [weak self] in self?.chooseRange() }
            rangeStartRow = first
            rangeEndRow = second
            let hint = UIFactory.captionLabel(L("Toutes les années : par exemple du 1er mai au 5 mai, chaque année."))
            periodDetailStack.addArrangedSubview(hint)
        }
    }

    private func selectedMonthText() -> String? {
        guard let month = selectedMonth else { return nil }
        let raw = Localizer.shared.monthYearText(year: month.year, month: month.month)
        return String(raw.prefix(1)).uppercased() + String(raw.dropFirst())
    }

    // MARK: - Feuilles de choix

    private func chooseMonth() {
        let months = availableMonths()
        guard !months.isEmpty else {
            Toast.show(L("Aucun mois disponible avec ces filtres."), in: view)
            return
        }
        let picker = MonthPickerViewController(months: months, selectedKey: selectedMonth?.key) { [weak self] month in
            self?.selectedMonth = month
            self?.monthRow?.setValue(self?.selectedMonthText() ?? "")
            self?.updatePreview()
        }
        present(picker, animated: true)
    }

    private func chooseSameDay() {
        let picker = DayMonthPickerViewController(mode: .single, start: startDay, end: endDay) { [weak self] start, _ in
            guard let self = self else { return }
            self.startDay = start
            self.sameDayRow?.setValue(start.text)
            self.updatePreview()
        }
        present(picker, animated: true)
    }

    private func chooseRange() {
        let picker = DayMonthPickerViewController(mode: .range, start: startDay, end: endDay) { [weak self] start, end in
            guard let self = self else { return }
            self.startDay = start
            self.endDay = end
            self.rangeStartRow?.setValue(start.text)
            self.rangeEndRow?.setValue(end.text)
            self.updatePreview()
        }
        present(picker, animated: true)
    }

    // MARK: - Calcul des éléments

    private func baseItems() -> [MediaItem] {
        let store = LibraryStore.shared
        return PhotoLibraryService.shared.items.filter { !store.isExcluded($0.id) && mediaFilter.matches($0) }
    }

    private func availableMonths() -> [PhotoAnalyzer.MonthInfo] {
        PhotoAnalyzer.months(in: baseItems())
    }

    private func matchingItems() -> [MediaItem] {
        var items = baseItems()
        switch period {
        case .random:
            break
        case .month:
            if let month = selectedMonth {
                items = items.filter { $0.monthKey == month.key }
            } else {
                items = []
            }
        case .sameDay:
            items = items.filter { item in
                guard let date = item.creationDate else { return false }
                return startDay.matches(date)
            }
        case .range:
            items = items.filter { item in
                guard let date = item.creationDate else { return false }
                return DayMonth.isBetween(date, start: startDay, end: endDay)
            }
        }
        return items
    }

    private func periodDetailText() -> String {
        switch period {
        case .random:
            return L("Aléatoire")
        case .month:
            return selectedMonthText() ?? L("Choisir un mois")
        case .sameDay:
            return LF("%@ · toutes les années", startDay.text)
        case .range:
            return LF("du %@ au %@ · toutes les années", startDay.text, endDay.text)
        }
    }

    private func refreshAll() {
        refreshPeriodDetail()
        updatePreview()
    }

    private func updatePreview() {
        let count = matchingItems().count
        previewTitle.text = LCount("%d élément prêt à être trié", "%d éléments prêts à être triés", count)
        previewDetail.text = "\(mediaFilter.title) · \(periodDetailText())"
        startButton.isEnabled = count > 0
        emptyHint.isHidden = count > 0
    }

    private func startTapped() {
        var items = matchingItems()
        guard !items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        if period == .random {
            items.shuffle()
        }
        let controller = SwipeViewController(items: items, mode: .normal,
                                            sessionTitle: "\(mediaFilter.title) · \(periodDetailText())")
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        glowView.applyTheme()
        mediaChips.values.forEach { $0.refreshStyle() }
        periodTiles.values.forEach { $0.applyTheme() }
        previewCard.applyTheme()
        refreshPreviewColors()
        startButton.applyStyle()
        monthRow?.isActive = false
        updatePreview()
    }

    @objc private func handleChange() {
        updatePreview()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}

// MARK: - Tuile de période

private final class PeriodTile: UIControl {

    private let iconView = UIImageView()
    private let captionLabel = UILabel()
    private let gradientLayer = CAGradientLayer()
    private let stack = UIStackView()

    override var isSelected: Bool {
        didSet { refreshStyle() }
    }

    init(title: String, symbol: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        layer.borderWidth = 0.7
        gradientLayer.startPoint = CGPoint(x: 0.1, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.9, y: 1)
        gradientLayer.cornerRadius = 16
        gradientLayer.masksToBounds = true
        layer.insertSublayer(gradientLayer, at: 0)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        iconView.image = UIImage(systemName: symbol,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))
            ?? UIImage(systemName: "sparkles", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold))

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .subheadline)
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.text = title
        captionLabel.textAlignment = .center
        captionLabel.numberOfLines = 0
        captionLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(captionLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 6
        stack.isUserInteractionEnabled = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 78),
            stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 10),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        refreshStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        let fit = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        return CGSize(width: UIView.noIntrinsicMetric, height: max(78, fit.height + 20))
    }

    func refreshStyle() {
        let theme = ThemeManager.shared
        if isSelected {
            backgroundColor = .clear
            gradientLayer.isHidden = false
            gradientLayer.colors = theme.accentGradientPair
            let onAccent = theme.accentForegroundColor
            iconView.tintColor = onAccent
            captionLabel.textColor = onAccent
            layer.borderWidth = 0
            layer.shadowColor = theme.accentFillColor.cgColor
            layer.shadowOpacity = theme.isDark ? 0.4 : 0.24
            layer.shadowRadius = 10
            layer.shadowOffset = CGSize(width: 0, height: 4)
            accessibilityTraits = [.button, .selected]
        } else {
            backgroundColor = theme.fillColor
            gradientLayer.isHidden = true
            iconView.tintColor = theme.accentColor
            captionLabel.textColor = .label
            layer.borderWidth = 0.7
            layer.borderColor = theme.cardBorderColor.resolvedColor(with: traitCollection).cgColor
            layer.shadowOpacity = 0
            accessibilityTraits = .button
        }
    }

    func applyTheme() {
        refreshStyle()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = layer.cornerRadius
    }

    override var isHighlighted: Bool {
        didSet {
            guard ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.14, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity
            }
        }
    }
}
