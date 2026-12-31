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

    private let items: [MediaItem]
    private let heading: String
    private let sections: [YearSection]

    private let summaryLabel = UILabel()
    private let collectionView: UICollectionView
    private let bottomBar = UIView()
    private let swipeButton: ActionButton

    init(items: [MediaItem], heading: String) {
        self.items = items
        self.heading = heading

        // Groupes par année (plus récente d'abord)
        var buckets: [Int: [MediaItem]] = [:]
        for item in items {
            buckets[item.year ?? -1, default: []].append(item)
        }
        let sortedKeys = buckets.keys.sorted { $0 > $1 }
        self.sections = sortedKeys.map { year in
            let list = (buckets[year] ?? []).sorted { $0.sortDate > $1.sortDate }
            let title: String
            if year < 0 {
                title = L("Date inconnue")
            } else {
                title = "\(year)"
            }
            return YearSection(title: title, items: list, bytes: list.reduce(0) { $0 + $1.fileSize })
        }

        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 6
        layout.minimumLineSpacing = 6
        layout.sectionInset = UIEdgeInsets(top: 8, left: 16, bottom: 16, right: 16)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        self.swipeButton = ActionButton(style: .primary, title: L("Balayer"), symbol: "hand.draw.fill", height: 50)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        navigationItem.title = heading
        navigationItem.largeTitleDisplayMode = .never
        setupLayout()

        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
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
        summaryLabel.translatesAutoresizingMaskIntoConstraints = false
        summaryLabel.font = .preferredFont(forTextStyle: .footnote)
        summaryLabel.textColor = .secondaryLabel
        summaryLabel.numberOfLines = 0
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        summaryLabel.text = "\(LCount("%d élément", "%d éléments", items.count)) · \(heading) · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"
        view.addSubview(summaryLabel)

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
        bottomBar.backgroundColor = ThemeManager.shared.cardColor
        view.addSubview(bottomBar)
        let hairline = UIView()
        hairline.translatesAutoresizingMaskIntoConstraints = false
        hairline.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        bottomBar.addSubview(hairline)
        bottomBar.addSubview(swipeButton)
        swipeButton.setTitleText(LF("Balayer (%d)", items.count))
        swipeButton.addAction(UIAction { [weak self] _ in self?.swipeTapped() }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            summaryLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            summaryLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            summaryLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            collectionView.topAnchor.constraint(equalTo: summaryLabel.bottomAnchor, constant: 4),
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
        let spacing: CGFloat = 6
        let side = floor((width - inset * 2 - spacing * (columns - 1)) / columns)
        return CGSize(width: side, height: side)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        referenceSizeForHeaderInSection section: Int) -> CGSize {
        CGSize(width: collectionView.bounds.width, height: 34)
    }

    // MARK: - Actions

    private func swipeTapped() {
        guard !items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        let controller = SwipeViewController(items: items, mode: .normal, sessionTitle: heading)
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    func applyTheme() {
        swipeButton.applyStyle()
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
        titleLabel.font = ThemeManager.roundedFont(size: 14, weight: .bold)
        titleLabel.textColor = .label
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
