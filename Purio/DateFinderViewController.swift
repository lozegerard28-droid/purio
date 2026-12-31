//
//  DateFinderViewController.swift
//  Purio
//
//  Onglet « Dates » : retrouver le même jour que toutes les années (tous les
//  1ers mai par exemple) ou une plage de jours appliquée à toutes les années,
//  puis voir les résultats et lancer le balayage dessus.
//

import UIKit

final class DateFinderViewController: UIViewController, ThemeRefreshable {

    private enum DayMode {
        case sameDay
        case range
    }

    private var dayMode: DayMode = .sameDay
    private var startDay: DayMonth
    private var endDay: DayMonth

    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var toggle: SegmentedToggleView?
    private let rowsContainer = UIStackView()
    private var dayRow: PickerRow?
    private var rangeStartRow: PickerRow?
    private var rangeEndRow: PickerRow?

    private let previewCard = GradientCardView(radius: 24)
    private let previewBadge = IconBadgeView(symbol: "calendar", tint: .white, background: UIColor.white.withAlphaComponent(0.22), size: 44)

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
    private let searchButton = ActionButton(style: .primary, title: L("Voir les photos"),
                                            symbol: "photo.on.rectangle.angled", height: 54)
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
        refreshDetail()
        updatePreview()

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleSettingsChange), name: .didUpdateAppSettings, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        updatePreview()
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
            UIFactory.titleLabel(L("Par date")),
            UIFactory.subtitleLabel(L("Retrouvez le même jour, année après année."))
        ])
        header.axis = .vertical
        header.spacing = 2
        contentStack.addArrangedSubview(header)
        contentStack.setCustomSpacing(18, after: header)

        // Bascule Même jour / Plage
        let segmented = SegmentedToggleView(items: [
            .init(title: L("Même jour"), symbol: "sun.max"),
            .init(title: L("Plage de jours"), symbol: "arrow.left.and.right")
        ], selectedIndex: 0)
        segmented.onChange = { [weak self] index in
            self?.setMode(index == 0 ? .sameDay : .range)
        }
        toggle = segmented
        contentStack.addArrangedSubview(segmented)

        // Carte du jour ou de la plage
        let card = CardView(radius: 22)
        rowsContainer.translatesAutoresizingMaskIntoConstraints = false
        rowsContainer.axis = .vertical
        rowsContainer.spacing = 10
        card.addSubview(rowsContainer)
        NSLayoutConstraint.activate([
            rowsContainer.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            rowsContainer.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            rowsContainer.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            rowsContainer.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(card)

        // Aperçu en dégradé
        previewTitle.font = ThemeManager.roundedScaledFont(size: 18, weight: .bold, textStyle: .headline)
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

        searchButton.addAction(UIAction { [weak self] _ in self?.searchTapped() }, for: .touchUpInside)
        contentStack.addArrangedSubview(searchButton)

        emptyHint.font = .preferredFont(forTextStyle: .footnote)
        emptyHint.textColor = .secondaryLabel
        emptyHint.numberOfLines = 0
        emptyHint.textAlignment = .center
        emptyHint.text = L("Aucune photo à cette date.")
        emptyHint.isHidden = true
        contentStack.addArrangedSubview(emptyHint)

        let tip = UIFactory.captionLabel(L("Astuce : dans les résultats, touchez « Balayer » pour trier ces photos une par une, façon Tinder."))
        tip.textAlignment = .center
        contentStack.addArrangedSubview(tip)
    }

    // MARK: - Mode et lignes

    private func setMode(_ mode: DayMode) {
        guard mode != dayMode else { return }
        dayMode = mode
        refreshDetail()
        updatePreview()
    }

    private func refreshDetail() {
        rowsContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        dayRow = nil
        rangeStartRow = nil
        rangeEndRow = nil

        switch dayMode {
        case .sameDay:
            let row = PickerRow(title: L("Jour"), value: startDay.text)
            row.addAction(UIAction { [weak self] _ in self?.chooseSameDay() }, for: .touchUpInside)
            rowsContainer.addArrangedSubview(row)
            dayRow = row
            rowsContainer.addArrangedSubview(UIFactory.captionLabel(L("Toutes les années : par exemple toutes les photos du 1er mai 2026, 2025, 2024…")))
        case .range:
            let first = PickerRow(title: L("Du"), value: startDay.text)
            let second = PickerRow(title: L("Au"), value: endDay.text)
            first.addAction(UIAction { [weak self] _ in self?.chooseRange() }, for: .touchUpInside)
            second.addAction(UIAction { [weak self] _ in self?.chooseRange() }, for: .touchUpInside)
            rowsContainer.addArrangedSubview(first)
            rowsContainer.addArrangedSubview(second)
            rangeStartRow = first
            rangeEndRow = second
            rowsContainer.addArrangedSubview(UIFactory.captionLabel(L("Toutes les années : par exemple du 1er mai au 5 mai, chaque année.")))
        }
    }

    private func chooseSameDay() {
        let picker = DayMonthPickerViewController(mode: .single, start: startDay, end: endDay) { [weak self] start, _ in
            guard let self = self else { return }
            self.startDay = start
            self.dayRow?.setValue(start.text)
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

    // MARK: - Résultats

    private func periodText() -> String {
        switch dayMode {
        case .sameDay:
            return LF("%@ · toutes les années", startDay.text)
        case .range:
            return LF("du %@ au %@ · toutes les années", startDay.text, endDay.text)
        }
    }

    private func matchingItems() -> [MediaItem] {
        let store = LibraryStore.shared
        let items = PhotoLibraryService.shared.items.filter { !store.isExcluded($0.id) }
        switch dayMode {
        case .sameDay:
            return PhotoAnalyzer.dayMatches(startDay, in: items)
        case .range:
            return PhotoAnalyzer.rangeMatches(start: startDay, end: endDay, in: items)
        }
    }

    private func updatePreview() {
        let items = matchingItems()
        let count = items.count
        let bytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        previewTitle.text = count == 0
            ? L("Aucune photo à cette date")
            : LCount("%d élément trouvé", "%d éléments trouvés", count)
        if count == 0 {
            previewDetail.text = periodText()
        } else {
            previewDetail.text = "\(periodText()) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"
        }
        searchButton.isEnabled = count > 0
        emptyHint.isHidden = count > 0
    }

    private func searchTapped() {
        let items = matchingItems()
        guard !items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        let controller = DateResultsViewController(items: items, heading: periodText())
        navigationController?.pushViewController(controller, animated: true)
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        glowView.applyTheme()
        refreshPreviewColors()
        previewCard.applyTheme()
        toggle?.applyTheme()
        previewCard.applyTheme()
        searchButton.applyStyle()
        updatePreview()
    }

    @objc private func handleChange() {
        updatePreview()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}
