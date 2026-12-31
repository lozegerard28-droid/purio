//
//  ReviewGridViewController.swift
//  Purio
//
//  Grille de nettoyage d'un outil (doublons, similaires, captures, floues,
//  Live, vidéos) : sélection multiple, sélection suggérée et ajout groupé
//  à la liste « À supprimer ».
//

import UIKit

final class ReviewGridViewController: UIViewController, ThemeRefreshable,
                                     UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    private let screenTitle: String
    private let symbolName: String
    private var groups: [PhotoAnalyzer.Group]
    private let showsGroupHeaders: Bool
    private var selection: Set<String>

    private let summaryBar = UIView()
    private let summaryLabel = UILabel()
    private let selectAllButton = UIButton(type: .system)
    private let collectionView: UICollectionView
    private let bottomBar = UIView()
    private let addButton: ActionButton
    private let emptyView: EmptyStateView

    // MARK: - Init

    init(title: String, symbol: String, groups: [PhotoAnalyzer.Group], showsGroupHeaders: Bool) {
        self.screenTitle = title
        self.symbolName = symbol
        self.groups = groups
        self.showsGroupHeaders = showsGroupHeaders

        var initialSelection = Set<String>()
        for group in groups {
            initialSelection.formUnion(group.preselectedIDs)
        }
        self.selection = initialSelection

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 6
        layout.minimumLineSpacing = 6
        layout.sectionInset = UIEdgeInsets(top: 8, left: 16, bottom: 16, right: 16)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        self.addButton = ActionButton(style: .primary, title: L("Ajouter à la liste"), symbol: "trash", height: 50)
        self.emptyView = EmptyStateView(symbol: "checkmark.seal.fill",
                                        title: L("Rien à nettoyer ici"),
                                        message: L("Aucun élément ne correspond dans votre photothèque."))
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        navigationItem.title = screenTitle
        navigationItem.largeTitleDisplayMode = .never
        setupBars()
        setupCollection()
        setupEmptyView()
        updateSummary()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChange),
                                               name: .libraryStoreDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        collectionView.reloadData()
        updateSummary()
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

    // MARK: - Disposition

    private func setupBars() {
        summaryBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(summaryBar)

        summaryLabel.translatesAutoresizingMaskIntoConstraints = false
        summaryLabel.font = .preferredFont(forTextStyle: .footnote)
        summaryLabel.textColor = .secondaryLabel
        summaryLabel.numberOfLines = 1
        summaryLabel.adjustsFontSizeToFitWidth = true
        summaryLabel.minimumScaleFactor = 0.7
        summaryBar.addSubview(summaryLabel)

        selectAllButton.translatesAutoresizingMaskIntoConstraints = false
        selectAllButton.titleLabel?.font = ThemeManager.roundedFont(size: 13, weight: .semibold)
        selectAllButton.setTitleColor(ThemeManager.shared.accentColor, for: .normal)
        selectAllButton.setContentHuggingPriority(.required, for: .horizontal)
        selectAllButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        selectAllButton.addAction(UIAction { [weak self] _ in self?.selectAllTapped() }, for: .touchUpInside)
        summaryBar.addSubview(selectAllButton)

        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.backgroundColor = ThemeManager.shared.cardColor
        view.addSubview(bottomBar)

        let hairline = UIView()
        hairline.translatesAutoresizingMaskIntoConstraints = false
        hairline.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        bottomBar.addSubview(hairline)

        bottomBar.addSubview(addButton)
        addButton.addAction(UIAction { [weak self] _ in self?.addTapped() }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            summaryBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            summaryBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            summaryBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            summaryLabel.leadingAnchor.constraint(equalTo: summaryBar.leadingAnchor, constant: 20),
            summaryLabel.topAnchor.constraint(equalTo: summaryBar.topAnchor, constant: 8),
            summaryLabel.bottomAnchor.constraint(equalTo: summaryBar.bottomAnchor, constant: -6),
            summaryLabel.trailingAnchor.constraint(lessThanOrEqualTo: selectAllButton.leadingAnchor, constant: -10),

            selectAllButton.trailingAnchor.constraint(equalTo: summaryBar.trailingAnchor, constant: -20),
            selectAllButton.centerYAnchor.constraint(equalTo: summaryLabel.centerYAnchor),
            selectAllButton.heightAnchor.constraint(equalToConstant: 34),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            hairline.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            hairline.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 0.7),

            addButton.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            addButton.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 20),
            addButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -20),
            addButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    private func setupCollection() {
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.alwaysBounceVertical = true
        collectionView.contentInset.bottom = 12
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(PhotoThumbnailCell.self, forCellWithReuseIdentifier: PhotoThumbnailCell.reuseIdentifier)
        collectionView.register(SectionHeaderView.self,
                                forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
                                withReuseIdentifier: SectionHeaderView.reuseIdentifier)
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: summaryBar.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor)
        ])
    }

    private func setupEmptyView() {
        view.addSubview(emptyView)
        NSLayoutConstraint.activate([
            emptyView.topAnchor.constraint(equalTo: summaryBar.bottomAnchor),
            emptyView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    // MARK: - Données

    private var visibleGroups: [PhotoAnalyzer.Group] {
        groups.filter { !$0.items.isEmpty }
    }

    private var allItems: [MediaItem] {
        visibleGroups.flatMap { $0.items }
    }

    // MARK: - UICollectionViewDataSource

    func numberOfSections(in collectionView: UICollectionView) -> Int {
        visibleGroups.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        visibleGroups[section].items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let item = visibleGroups[indexPath.section].items[indexPath.item]
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoThumbnailCell.reuseIdentifier, for: indexPath) as! PhotoThumbnailCell
        cell.configure(with: item, selected: selection.contains(item.id), allowsSelection: true)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, viewForSupplementaryElementOfKind kind: String,
                        at indexPath: IndexPath) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind,
                                                                     withReuseIdentifier: SectionHeaderView.reuseIdentifier,
                                                                     for: indexPath) as! SectionHeaderView
        let group = visibleGroups[indexPath.section]
        let bytes = ByteCountFormatter.string(fromByteCount: group.totalBytes, countStyle: .file)
        header.titleLabel.text = LF("Groupe %d · %@ · %@",
                                    indexPath.section + 1,
                                    LCount("%d élément", "%d éléments", group.items.count),
                                    bytes)
        return header
    }

    // MARK: - UICollectionViewDelegateFlowLayout

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        itemSideSize()
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        referenceSizeForHeaderInSection section: Int) -> CGSize {
        guard showsGroupHeaders, visibleGroups.count > 1 else { return .zero }
        return CGSize(width: collectionView.bounds.width, height: 34)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = visibleGroups[indexPath.section].items[indexPath.item]
        ThemeManager.shared.selectionHaptic()
        if selection.contains(item.id) {
            selection.remove(item.id)
        } else {
            selection.insert(item.id)
        }
        collectionView.reloadItems(at: [indexPath])
        updateSummary()
    }

    private func itemSideSize() -> CGSize {
        let width = view.bounds.width
        guard width > 0 else { return CGSize(width: 100, height: 100) }
        let columns: CGFloat = width > 600 ? 5 : 3
        let inset: CGFloat = 16
        let spacing: CGFloat = 6
        let side = floor((width - inset * 2 - spacing * (columns - 1)) / columns)
        return CGSize(width: side, height: side)
    }

    // MARK: - Actions

    private func selectAllTapped() {
        ThemeManager.shared.selectionHaptic()
        let items = allItems
        let allSelected = !items.isEmpty && items.allSatisfy { selection.contains($0.id) }
        if allSelected {
            selection.removeAll()
        } else {
            selection.formUnion(items.map { $0.id })
        }
        collectionView.reloadData()
        updateSummary()
    }

    private func addTapped() {
        let selected = allItems.filter { selection.contains($0.id) }
        guard !selected.isEmpty else { return }
        LibraryStore.shared.markPendingDelete(ids: selected.map { $0.id })
        ThemeManager.shared.notificationHaptic(.success)
        Toast.show(LCount("%d élément ajouté à la liste à supprimer",
                          "%d éléments ajoutés à la liste à supprimer", selected.count), in: view)
        removeExcludedItems()
    }

    private func removeExcludedItems() {
        let store = LibraryStore.shared
        groups = groups.compactMap { group in
            let kept = group.items.filter { !store.isExcluded($0.id) }
            guard !kept.isEmpty else { return nil }
            let ids = Set(kept.map { $0.id })
            return PhotoAnalyzer.Group(items: kept, preselectedIDs: group.preselectedIDs.intersection(ids))
        }
        let remaining = Set(allItems.map { $0.id })
        selection.formIntersection(remaining)
        collectionView.reloadData()
        updateSummary()
    }

    private func updateSummary() {
        let items = allItems
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        let selectedItems = items.filter { selection.contains($0.id) }
        let selectedBytes = selectedItems.reduce(Int64(0)) { $0 + $1.fileSize }
        let totalText = "\(LCount("%d élément", "%d éléments", items.count)) · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"

        if items.isEmpty {
            summaryLabel.text = ""
        } else if selectedItems.isEmpty {
            summaryLabel.text = totalText
        } else {
            summaryLabel.text = "\(totalText) — \(LCount("%d sélectionné", "%d sélectionnés", selectedItems.count)) · \(ByteCountFormatter.string(fromByteCount: selectedBytes, countStyle: .file))"
        }

        let allSelected = !items.isEmpty && items.allSatisfy { selection.contains($0.id) }
        selectAllButton.setTitle(allSelected ? L("Tout désélectionner") : L("Tout sélectionner"), for: .normal)
        selectAllButton.isHidden = items.isEmpty

        addButton.setTitleText(selectedItems.isEmpty ? L("Ajouter à la liste") : LF("Ajouter à la liste (%d)", selectedItems.count))
        addButton.isEnabled = !selectedItems.isEmpty
        emptyView.isHidden = !items.isEmpty
        collectionView.isHidden = items.isEmpty
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        addButton.applyStyle()
        selectAllButton.setTitleColor(ThemeManager.shared.accentColor, for: .normal)
        collectionView.reloadData()
    }

    @objc private func handleStoreChange() {
        removeExcludedItems()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}

// MARK: - En-tête de groupe

private final class SectionHeaderView: UICollectionReusableView {

    static let reuseIdentifier = "SectionHeaderView"
    let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedFont(size: 13, weight: .semibold)
        titleLabel.textColor = .secondaryLabel
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        addSubview(titleLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
