//
//  DateResultsViewController.swift
//  Purio
//
//  Résultats d'une recherche par date : grille groupée par année et bouton
//  « Balayer » qui lance le tri façon Tinder sur tous ces éléments.
//

import UIKit

final class DateResultsViewController: UIViewController, ThemeRefreshable,
                                       UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    private struct YearSection {
        let title: String
        let items: [MediaItem]
        let bytes: Int64
    }

    private let sourceItems: [MediaItem]
    private var items: [MediaItem]
    private let heading: String
    private var sections: [YearSection] = []

    private let glowView = BackgroundGlowView()
    private let summaryCard = CardView(radius: 20)
    private let summaryBadge = IconBadgeView(symbol: "calendar", tint: ThemeManager.shared.accentColor, size: 44)
    private let summaryTitle = UILabel()
    private let summaryDetail = UILabel()
    private let collectionView: UICollectionView
    private let bottomBar = UIView()
    private let swipeButton: ActionButton

    private static func makeSections(from items: [MediaItem]) -> [YearSection] {
        // Groupes par année (plus récente d'abord)
        var buckets: [Int: [MediaItem]] = [:]
        for item in items {
            buckets[item.year ?? -1, default: []].append(item)
        }
        let sortedKeys = buckets.keys.sorted { $0 > $1 }
        return sortedKeys.map { year in
            let list = (buckets[year] ?? []).sorted { $0.sortDate > $1.sortDate }
            let title: String
            if year < 0 {
                title = L("Date inconnue")
            } else {
                title = "\(year)"
            }
            return YearSection(title: title, items: list, bytes: list.reduce(0) { $0 + $1.fileSize })
        }
    }

    init(items: [MediaItem], heading: String) {
        self.sourceItems = items
        self.items = items
        self.heading = heading
        self.sections = DateResultsViewController.makeSections(from: items)

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 10, left: 16, bottom: 16, right: 16)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        self.swipeButton = ActionButton(style: .primary, title: L("Balayer"), symbol: "hand.draw.fill", height: 52)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        view.addSubview(glowView)
        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        navigationItem.title = heading
        navigationItem.largeTitleDisplayMode = .never
        setupLayout()

        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleLibraryChange),
                                               name: .libraryDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleLibraryChange),
                                               name: .libraryStoreDidChange, object: nil)
        rebuildData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.collectionView.collectionViewLayout.invalidateLayout()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupLayout() {
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSize }

        summaryTitle.translatesAutoresizingMaskIntoConstraints = false
        summaryTitle.font = ThemeManager.roundedScaledFont(size: 18, weight: .bold, textStyle: .headline)
        summaryTitle.adjustsFontForContentSizeCategory = true
        summaryTitle.textColor = .label
        summaryTitle.numberOfLines = 0
        summaryTitle.text = LCount("%d élément trouvé", "%d éléments trouvés", items.count)

        summaryDetail.translatesAutoresizingMaskIntoConstraints = false
        summaryDetail.font = .preferredFont(forTextStyle: .footnote)
        summaryDetail.textColor = .secondaryLabel
        summaryDetail.numberOfLines = 0
        summaryDetail.text = "\(heading) · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"

        let textStack = UIStackView(arrangedSubviews: [summaryTitle, summaryDetail])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2

        let row = UIStackView(arrangedSubviews: [summaryBadge, textStack])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        summaryCard.addSubview(row)
        view.addSubview(summaryCard)

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.alwaysBounceVertical = true
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(PhotoThumbnailCell.self, forCellWithReuseIdentifier: PhotoThumbnailCell.reuseIdentifier)
        collectionView.register(DateSectionHeaderView.self,
                                forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                                withReuseIdentifier: DateSectionHeaderView.reuseIdentifier)
        view.addSubview(collectionView)

        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.backgroundColor = ThemeManager.shared.elevatedCardColor
        view.addSubview(bottomBar)
        let hairline = UIView()
        hairline.translatesAutoresizingMaskIntoConstraints = false
        hairline.backgroundColor = UIColor.separator.withAlphaComponent(0.28)
        bottomBar.addSubview(hairline)
        bottomBar.addSubview(swipeButton)
        swipeButton.setTitleText(LF("Balayer (%d)", items.count))
        swipeButton.addAction(UIAction { [weak self] _ in self?.swipeTapped() }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            summaryCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            summaryCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            summaryCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            row.topAnchor.constraint(equalTo: summaryCard.topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: summaryCard.bottomAnchor, constant: -14),
            row.leadingAnchor.constraint(equalTo: summaryCard.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: summaryCard.trailingAnchor, constant: -14),

            collectionView.topAnchor.constraint(equalTo: summaryCard.bottomAnchor, constant: 2),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            hairline.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            hairline.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 0.7),

            swipeButton.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            swipeButton.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 20),
            swipeButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -20),
            swipeButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    // MARK: - UICollectionViewDataSource

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        sections.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        sections[section].items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let item = sections[indexPath.section].items[indexPath.item]
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoThumbnailCell.reuseIdentifier, for: indexPath) as! PhotoThumbnailCell
        cell.configure(with: item, selected: false, allowsSelection: false)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind,
                                                                     withReuseIdentifier: DateSectionHeaderView.reuseIdentifier,
                                                                     for: indexPath) as! DateSectionHeaderView
        let section = sections[indexPath.section]
        let bytes = ByteCountFormatter.string(fromByteCount: section.bytes, countStyle: .file)
        header.titleLabel.text = "\(section.title) · \(LCount("%d élément", "%d éléments", section.items.count)) · \(bytes)"
        return header
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = view.bounds.width
        guard width > 0 else { return CGSize(width: 100, height: 100) }
        let columns: CGFloat = width > 600 ? 5 : 3
        let inset: CGFloat = 16
        let spacing: CGFloat = 8
        let side = floor((width - inset * 2 - spacing * (columns - 1)) / columns)
        return CGSize(width: side, height: side)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        referenceSizeForHeaderInSection section: Int) -> CGSize {
        CGSize(width: collectionView.bounds.width, height: 38)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = sections[indexPath.section].items[indexPath.item]
        guard let start = items.firstIndex(where: { $0.id == item.id }) else { return }
        ThemeManager.shared.selectionHaptic()
        let viewer = PhotoViewerViewController(items: items, startIndex: start, selectedIDs: [], title: heading)
        viewer.modalPresentationStyle = .fullScreen
        present(viewer, animated: true)
    }

    // MARK: - Actions

    private func swipeTapped() {
        guard !items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        let controller = SwipeViewController(items: items, mode: .normal, sessionTitle: heading)
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    // MARK: - Mise à jour en direct

    @objc private func handleLibraryChange() {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in self?.rebuildData() }
            return
        }
        rebuildData()
    }

    /// Recalcule les éléments affichés : retire ceux qui ont été supprimés,
    /// gardés ou ajoutés à la liste à supprimer après l'ouverture des résultats.
    private func rebuildData() {
        guard isViewLoaded else { return }
        let service = PhotoLibraryService.shared
        let store = LibraryStore.shared
        let libraryLoaded = service.isLoaded
        let existing = Set(service.items.map { $0.id })
        items = sourceItems.filter { item in
            if libraryLoaded && !existing.contains(item.id) { return false }
            if store.isExcluded(item.id) { return false }
            return true
        }
        sections = DateResultsViewController.makeSections(from: items)
        updateSummary()
        collectionView.reloadData()
    }

    private func updateSummary() {
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        summaryTitle.text = LCount("%d élément trouvé", "%d éléments trouvés", items.count)
        summaryDetail.text = "\(heading) · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"
        swipeButton.setTitleText(LF("Balayer (%d)", items.count))
        swipeButton.isEnabled = !items.isEmpty
    }

    func applyTheme() {
        glowView.applyTheme()
        swipeButton.applyStyle()
        summaryBadge.setTint(ThemeManager.shared.accentColor)
        bottomBar.backgroundColor = ThemeManager.shared.elevatedCardColor
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}

// MARK: - En-tête d'année

private final class DateSectionHeaderView: UICollectionReusableView {

    static let reuseIdentifier = "DateSectionHeaderView"
    let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 15, weight: .bold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 0
        addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            titleLabel.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 4)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
