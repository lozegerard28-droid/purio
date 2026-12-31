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

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var mediaChips: [MediaFilter: ChipButton] = [:]
    private var periodChips: [String: ChipButton] = [:]
    private let periodDetailStack = UIStackView()
    private var monthRow: PickerRow?
    private var sameDayRow: PickerRow?
    private var rangeStartRow: PickerRow?
    private var rangeEndRow: PickerRow?

    private let previewBadge = IconBadgeView(symbol: "square.grid.2x2.fill", tint: ThemeManager.shared.accentColor, size: 42)
    private let previewTitle = UILabel()
    private let previewDetail = UILabel()
    private let startButton = ActionButton(style: .primary, title: L("Commencer le balayage"),
                                           symbol: "hand.draw.fill", height: 54)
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
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInset.bottom = 92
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

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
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

        // Période
        var periodButtons: [UIButton] = []
        for value in Period.allCases {
            let chip = ChipButton(title: value.title, symbol: value.symbol)
            chip.isSelected = value == period
            chip.addAction(UIAction { [weak self] _ in self?.selectPeriod(value) }, for: .touchUpInside)
            periodChips[value.title] = chip
            periodButtons.append(chip)
        }
        let periodCard = CardView(radius: 16)
        let periodStack = UIStackView()
        periodStack.translatesAutoresizingMaskIntoConstraints = false
        periodStack.axis = .vertical
        periodStack.spacing = 10
        let periodTitle = UILabel()
        periodTitle.font = ThemeManager.roundedFont(size: 16, weight: .bold)
        periodTitle.textColor = .label
        periodTitle.text = L("Période")
        periodStack.addArrangedSubview(periodTitle)
        periodStack.addArrangedSubview(makeChipScroll(periodButtons))

        periodDetailStack.axis = .vertical
        periodDetailStack.spacing = 8
        periodStack.addArrangedSubview(periodDetailStack)

        periodCard.addSubview(periodStack)
        NSLayoutConstraint.activate([
            periodStack.topAnchor.constraint(equalTo: periodCard.topAnchor, constant: 16),
            periodStack.bottomAnchor.constraint(equalTo: periodCard.bottomAnchor, constant: -16),
            periodStack.leadingAnchor.constraint(equalTo: periodCard.leadingAnchor, constant: 16),
            periodStack.trailingAnchor.constraint(equalTo: periodCard.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(periodCard)

        // Aperçu
        let previewCard = CardView(radius: 16)
        previewTitle.font = ThemeManager.roundedFont(size: 16, weight: .semibold)
        previewTitle.textColor = .label
        previewTitle.numberOfLines = 0
        previewDetail.font = .preferredFont(forTextStyle: .footnote)
        previewDetail.textColor = .secondaryLabel
        previewDetail.numberOfLines = 0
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
            previewRow.topAnchor.constraint(equalTo: previewCard.topAnchor, constant: 14),
            previewRow.bottomAnchor.constraint(equalTo: previewCard.bottomAnchor, constant: -14),
            previewRow.leadingAnchor.constraint(equalTo: previewCard.leadingAnchor, constant: 14),
            previewRow.trailingAnchor.constraint(equalTo: previewCard.trailingAnchor, constant: -14)
        ])
        contentStack.addArrangedSubview(previewCard)

        contentStack.addArrangedSubview(startButton)
        startButton.addAction(UIAction { [weak self] _ in self?.startTapped() }, for: .touchUpInside)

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
            scroll.heightAnchor.constraint(equalToConstant: 38)
        ])
        return scroll
    }

    private func makeCard(title: String, content: UIView) -> UIView {
        let card = CardView(radius: 16)
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 10
        let label = UILabel()
        label.font = ThemeManager.roundedFont(size: 16, weight: .bold)
        label.textColor = .label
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
        for (title, chip) in periodChips {
            let match = title == value.title
            chip.isSelected = match
            chip.refreshStyle()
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
        previewBadge.setTint(ThemeManager.shared.accentColor)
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
        mediaChips.values.forEach { $0.refreshStyle() }
        periodChips.values.forEach { $0.refreshStyle() }
        previewBadge.setTint(ThemeManager.shared.accentColor)
        startButton.applyStyle()
        monthRow?.isActive = false
    }

    @objc private func handleChange() {
        updatePreview()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}
