//
//  KeptViewController.swift
//  Purio
//
//  « Photos gardées » (depuis Réglages) : éléments exclus des autres listes,
//  retrait individuel et bouton « Réviser » qui relance le balayage dessus.
//

import UIKit

final class KeptViewController: UIViewController, ThemeRefreshable,
                                UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    private var items: [MediaItem] = []
    private let glowView = BackgroundGlowView()

    private let summaryCard = CardView(radius: 24)
    private let summaryBadge = IconBadgeView(symbol: "heart.fill", tint: ThemeManager.shared.accentColor, size: 44)
    private let countLabel = UILabel()
    private let sizeLabel = UILabel()
    private let collectionView: UICollectionView
    private let bottomBar = UIView()
    private let reviewButton: ActionButton
    private let emptyView: EmptyStateView

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 10, left: 16, bottom: 16, right: 16)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        self.reviewButton = ActionButton(style: .primary, title: L("Réviser"), symbol: "hand.draw.fill", height: 50)
        self.emptyView = EmptyStateView(symbol: "heart",
                                        title: L("Aucune photo gardée"),
                                        message: L("Lors d'un balayage, glissez à droite pour garder une photo. Elle sera exclue des autres listes et vous pourrez la réviser ici."))
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Cycle de vie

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
        navigationItem.title = L("Photos gardées")
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: L("Vider"), style: .plain,
                                                            target: self, action: #selector(clearTapped))
        navigationController?.navigationBar.tintColor = ThemeManager.shared.accentColor

        setupLayout()
        refresh()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChange),
                                               name: .libraryStoreDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleLibraryChange),
                                               name: .libraryDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        refresh()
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

    private func setupLayout() {
        view.addSubview(summaryCard)

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = ThemeManager.roundedFont(size: 22, weight: .bold)
        countLabel.textColor = .label
        countLabel.adjustsFontSizeToFitWidth = true
        countLabel.minimumScaleFactor = 0.7

        sizeLabel.translatesAutoresizingMaskIntoConstraints = false
        sizeLabel.font = .preferredFont(forTextStyle: .footnote)
        sizeLabel.textColor = .secondaryLabel
        sizeLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [countLabel, sizeLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 1

        let row = UIStackView(arrangedSubviews: [summaryBadge, textStack])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 14
        summaryCard.addSubview(row)

        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.alwaysBounceVertical = true
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(PhotoThumbnailCell.self, forCellWithReuseIdentifier: PhotoThumbnailCell.reuseIdentifier)
        view.addSubview(collectionView)

        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.backgroundColor = ThemeManager.shared.elevatedCardColor
        view.addSubview(bottomBar)

        let hairline = UIView()
        hairline.translatesAutoresizingMaskIntoConstraints = false
        hairline.backgroundColor = UIColor.separator.withAlphaComponent(0.28)
        bottomBar.addSubview(hairline)

        bottomBar.addSubview(reviewButton)
        reviewButton.addAction(UIAction { [weak self] _ in self?.reviewTapped() }, for: .touchUpInside)

        view.addSubview(emptyView)

        NSLayoutConstraint.activate([
            summaryCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            summaryCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            summaryCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            row.topAnchor.constraint(equalTo: summaryCard.topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: summaryCard.bottomAnchor, constant: -16),
            row.leadingAnchor.constraint(equalTo: summaryCard.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: summaryCard.trailingAnchor, constant: -16),

            collectionView.topAnchor.constraint(equalTo: summaryCard.bottomAnchor, constant: 4),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            emptyView.topAnchor.constraint(equalTo: summaryCard.bottomAnchor, constant: 4),
            emptyView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            hairline.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            hairline.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 0.7),

            reviewButton.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            reviewButton.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 20),
            reviewButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -20),
            reviewButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    // MARK: - Données

    private func refresh() {
        let kept = LibraryStore.shared.keptIDs
        items = PhotoLibraryService.shared.items.filter { kept.contains($0.id) }
        collectionView.reloadData()
        updateUI()
    }

    private func updateUI() {
        let bytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        if items.isEmpty {
            countLabel.text = L("Aucune photo gardée")
            sizeLabel.text = L("Elles seront exclues des autres listes et révisables ici.")
        } else {
            countLabel.text = LCount("%d photo gardée", "%d photos gardées", items.count)
            sizeLabel.text = LF("%@ · exclues des autres listes", ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
        }
        reviewButton.setTitleText(items.isEmpty ? L("Réviser") : LF("Réviser (%d)", items.count))
        reviewButton.isEnabled = !items.isEmpty
        navigationItem.rightBarButtonItem?.isEnabled = !items.isEmpty
        emptyView.isHidden = !items.isEmpty
        collectionView.isHidden = items.isEmpty
    }

    // MARK: - UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let item = items[indexPath.item]
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoThumbnailCell.reuseIdentifier, for: indexPath) as! PhotoThumbnailCell
        cell.configure(with: item, selected: false, allowsSelection: false, allowsRemoval: true)
        cell.onRemove = { [weak self] in
            self?.removeFromKept(item.id)
        }
        return cell
    }

    // MARK: - UICollectionViewDelegateFlowLayout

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

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let item = items[indexPath.item]
        guard let start = items.firstIndex(where: { $0.id == item.id }) else { return }
        ThemeManager.shared.selectionHaptic()
        let viewer = PhotoViewerViewController(items: items, startIndex: start, selectedIDs: [], title: L("Photos gardées"))
        viewer.modalPresentationStyle = .fullScreen
        present(viewer, animated: true)
    }

    // MARK: - Actions

    private func removeFromKept(_ id: String) {
        ThemeManager.shared.selectionHaptic()
        LibraryStore.shared.removeFromKept(id)
        Toast.show(L("Retirée des photos gardées"), in: view)
        // Le changement du store poste .libraryStoreDidChange → handleStoreChange → refresh().
    }

    @objc private func clearTapped() {
        guard !items.isEmpty else { return }
        let alert = UIAlertController(title: L("Vider la liste des gardées ?"),
                                      message: L("Ces photos réapparaîtront dans les listes de nettoyage."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Annuler"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Vider"), style: .destructive) { _ in
            // Le changement du store poste .libraryStoreDidChange → refresh().
            LibraryStore.shared.clearKept()
        })
        present(alert, animated: true)
    }

    private func reviewTapped() {
        let kept = LibraryStore.shared.keptIDs
        let reviewItems = PhotoLibraryService.shared.items.filter { kept.contains($0.id) }
        guard !reviewItems.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        let controller = SwipeViewController(items: reviewItems,
                                            mode: .reviewKept,
                                            sessionTitle: L("Révision des gardées"))
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        glowView.applyTheme()
        reviewButton.applyStyle()
        summaryBadge.setTint(ThemeManager.shared.accentColor)
        bottomBar.backgroundColor = ThemeManager.shared.elevatedCardColor
        emptyView.applyTheme()
    }

    @objc private func handleStoreChange() {
        refresh()
    }

    @objc private func handleLibraryChange() {
        refresh()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }
}
