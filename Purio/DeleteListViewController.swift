//
//  DeleteListViewController.swift
//  Purio
//
//  Liste « À supprimer » (remplie par le balayage et les outils) :
//  retrait d'un élément, vidage, suppression groupée avec la confirmation
//  d'iOS, puis récapitulatif de l'espace libéré.
//

import UIKit

final class DeleteListViewController: UIViewController, ThemeRefreshable,
                                      UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {

    private var items: [MediaItem] = []
    private let glowView = BackgroundGlowView()

    private let summaryCard = CardView(radius: 24)
    private let summaryBadge = IconBadgeView(symbol: "trash.fill", tint: .systemRed, size: 44)
    private let countLabel = UILabel()
    private let sizeLabel = UILabel()
    private let collectionView: UICollectionView
    private let bottomBar = UIView()
    private let deleteButton: ActionButton
    private let emptyView: EmptyStateView

    override init(nibName nibNameOrNil: String?, bundle nibBundleOrNil: Bundle?) {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 8
        layout.sectionInset = UIEdgeInsets(top: 10, left: 16, bottom: 16, right: 16)
        self.collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        self.deleteButton = ActionButton(style: .destructive, title: L("Supprimer"), symbol: "trash.fill", height: 50)
        self.emptyView = EmptyStateView(symbol: "trash",
                                        title: L("Votre liste est vide"),
                                        message: L("Balayez vos photos ou ajoutez-en depuis un outil pour les retrouver ici avant de les supprimer."))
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
        navigationItem.title = L("À supprimer")
        navigationItem.largeTitleDisplayMode = .never
        configureNavigationBar()

        // Bouton de fermeture uniquement quand la liste est présentée en feuille
        // (dans la barre d'onglets, c'est un onglet à part entière).
        let isModal = presentingViewController != nil || navigationController?.presentingViewController != nil
        if isModal {
            let closeItem = UIBarButtonItem(image: UIImage(systemName: "xmark",
                                                           withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)),
                                            style: .plain, target: self, action: #selector(closeTapped))
            closeItem.accessibilityLabel = L("Fermer")
            navigationItem.leftBarButtonItem = closeItem
        }
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: L("Vider"), style: .plain,
                                                            target: self, action: #selector(clearTapped))

        setupLayout()
        refresh()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChange),
                                               name: .libraryStoreDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleLibraryChange),
                                               name: .libraryDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleSettingsChange),
                                               name: .didUpdateAppSettings, object: nil)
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

    private func configureNavigationBar() {
        guard let nav = navigationController else { return }
        nav.navigationBar.tintColor = ThemeManager.shared.accentColor
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [
            .font: ThemeManager.roundedFont(size: 17, weight: .semibold),
            .foregroundColor: UIColor.label
        ]
        nav.navigationBar.standardAppearance = appearance
        nav.navigationBar.scrollEdgeAppearance = appearance
        nav.navigationBar.compactAppearance = appearance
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

        bottomBar.addSubview(deleteButton)
        deleteButton.addAction(UIAction { [weak self] _ in self?.deleteTapped() }, for: .touchUpInside)

        view.addSubview(emptyView)

        NSLayoutConstraint.activate([
            summaryCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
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

            deleteButton.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            deleteButton.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 20),
            deleteButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -20),
            deleteButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8)
        ])
    }

    // MARK: - Données

    private func refresh() {
        let pending = LibraryStore.shared.pendingDeleteIDs
        items = PhotoLibraryService.shared.items.filter { pending.contains($0.id) }
        collectionView.reloadData()
        updateUI()
    }

    private func updateUI() {
        let bytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        if items.isEmpty {
            countLabel.text = L("Liste vide")
            sizeLabel.text = L("Ajoutez des photos depuis un outil ou un balayage.")
        } else {
            countLabel.text = LCount("%d élément", "%d éléments", items.count)
            sizeLabel.text = LF("%@ à récupérer", ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
        }
        deleteButton.setTitleText(items.isEmpty ? L("Supprimer") : LF("Supprimer (%d)", items.count))
        deleteButton.isEnabled = !items.isEmpty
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
            self?.removeFromList(item.id)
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

    // MARK: - Actions

    private func removeFromList(_ id: String) {
        ThemeManager.shared.selectionHaptic()
        LibraryStore.shared.removeFromPending(id)
        Toast.show(L("Retiré de la liste"), in: view)
        // Le changement du store poste .libraryStoreDidChange → handleStoreChange → refresh().
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func clearTapped() {
        guard !items.isEmpty else { return }
        let alert = UIAlertController(title: L("Vider la liste ?"),
                                      message: L("Les éléments restent dans votre photothèque."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Annuler"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Vider"), style: .destructive) { _ in
            // Le changement du store poste .libraryStoreDidChange → refresh().
            LibraryStore.shared.clearPending()
        })
        present(alert, animated: true)
    }

    private func deleteTapped() {
        let ids = items.map { $0.id }
        guard !ids.isEmpty else { return }
        let alert = UIAlertController(title: LCount("Supprimer %d élément ?", "Supprimer %d éléments ?", ids.count),
                                      message: L("Ils seront placés dans « Supprimées récemment » pendant 30 jours."),
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Annuler"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Supprimer"), style: .destructive) { [weak self] _ in
            self?.performDelete(ids: ids)
        })
        present(alert, animated: true)
    }

    private func performDelete(ids: [String]) {
        let overlay = ProgressOverlay.show(in: view,
                                           title: L("Suppression en cours…"),
                                           detail: nil,
                                           cancellable: false,
                                           onCancel: nil)
        PhotoLibraryService.shared.delete(ids: ids) { [weak self] success, freed, count in
            overlay.dismiss()
            guard let self = self else { return }
            if success {
                ThemeManager.shared.notificationHaptic(.success)
                self.refresh()
                let successView = DeleteSuccessOverlay(freedBytes: freed, count: count) { [weak self] in
                    guard let self = self else { return }
                    if self.presentingViewController != nil || self.navigationController?.presentingViewController != nil {
                        self.dismiss(animated: true)
                    }
                }
                self.view.addSubview(successView)
                NSLayoutConstraint.activate([
                    successView.topAnchor.constraint(equalTo: self.view.topAnchor),
                    successView.bottomAnchor.constraint(equalTo: self.view.bottomAnchor),
                    successView.leadingAnchor.constraint(equalTo: self.view.leadingAnchor),
                    successView.trailingAnchor.constraint(equalTo: self.view.trailingAnchor)
                ])
            } else {
                ThemeManager.shared.notificationHaptic(.error)
                self.refresh()
                let errorAlert = UIAlertController(title: L("Suppression impossible"),
                                                   message: L("iOS n'a pas pu supprimer ces éléments. Réessayez."),
                                                   preferredStyle: .alert)
                errorAlert.addAction(UIAlertAction(title: L("OK"), style: .default))
                self.present(errorAlert, animated: true)
            }
        }
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        glowView.applyTheme()
        deleteButton.applyStyle()
        summaryBadge.setTint(.systemRed)
        bottomBar.backgroundColor = ThemeManager.shared.elevatedCardColor
        emptyView.applyTheme()
        configureNavigationBar()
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

// MARK: - Récapitulatif après suppression

private final class DeleteSuccessOverlay: UIView {

    init(freedBytes: Int64, count: Int, onDone: @escaping () -> Void) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.backgroundColor

        let card = CardView(radius: 22)
        addSubview(card)

        let badge = IconBadgeView(symbol: "checkmark.seal.fill", tint: ThemeManager.shared.successColor, size: 76)
        let titleLabel = UILabel()
        titleLabel.font = ThemeManager.roundedFont(size: 22, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.text = count > 0 ? L("Nettoyage terminé") : L("Liste mise à jour")

        let bytesLabel = UILabel()
        bytesLabel.font = ThemeManager.roundedFont(size: 32, weight: .bold)
        bytesLabel.textColor = ThemeManager.shared.successColor
        bytesLabel.textAlignment = .center
        bytesLabel.adjustsFontSizeToFitWidth = true
        bytesLabel.minimumScaleFactor = 0.6
        bytesLabel.text = ByteCountFormatter.string(fromByteCount: freedBytes, countStyle: .file)

        let detailLabel = UILabel()
        detailLabel.font = .preferredFont(forTextStyle: .subheadline)
        detailLabel.textColor = .secondaryLabel
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 0
        detailLabel.text = count > 0
            ? "\(LCount("%d élément supprimé", "%d éléments supprimés", count)) · \(L("libérés"))"
            : L("Aucun élément n'a été supprimé.")

        let button = ActionButton(style: .primary, title: L("Terminé"), height: 50)
        button.addAction(UIAction { [weak self] _ in
            guard let self = self else { return }
            UIView.animate(withDuration: 0.2, animations: { self.alpha = 0 }) { _ in
                self.removeFromSuperview()
                onDone()
            }
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [badge, titleLabel, bytesLabel, detailLabel, button])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.setCustomSpacing(16, after: detailLabel)
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: centerXAnchor),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 330),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 26),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            button.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        alpha = 0
        UIView.animate(withDuration: 0.25) { self.alpha = 1 }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
