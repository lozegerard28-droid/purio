//
//  SwipeSetupViewController.swift
//  Purio
//
//  Onglet « Balayage » : tableau de bord façon Purio.
//  En-tête (titre, poids total, état), carrousel horizontal de catégories de
//  balayage avec vraie miniature et anneau de progression, liste par mois
//  (« X sur Y triés », anneau ou coche « Trié »), et barre flottante en bas
//  (sélection à supprimer + Supprimer, ou lancement rapide).
//

import UIKit
import Photos

final class SwipeSetupViewController: UIViewController, ThemeRefreshable {

    // MARK: - Modèles

    private enum SortOrder {
        case recent
        case oldest
        case largest

        var label: String {
            switch self {
            case .recent: return L("Plus récents")
            case .oldest: return L("Plus anciens")
            case .largest: return L("Plus volumineux")
            }
        }

        var next: SortOrder {
            switch self {
            case .recent: return .oldest
            case .oldest: return .largest
            case .largest: return .recent
            }
        }
    }

    private enum CategoryAction {
        case swipe(items: [MediaItem], shuffle: Bool, filterExcluded: Bool, mode: SwipeViewController.Mode)
        case pickSameDay
        case pickRange
    }

    private struct CategoryModel {
        let key: String
        let title: String
        let symbol: String
        let count: Int
        let total: Int
        let done: Int
        let thumbID: String?
        let action: CategoryAction
    }

    private struct MonthModel {
        let key: Int
        let title: String
        let total: Int
        let sorted: Int
        let bytes: Int64
        let thumbID: String?
        let items: [MediaItem]
        let untriaged: [MediaItem]
    }

    // MARK: - Vues

    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let sortButton = UIButton(type: .system)
    private let titleLabel = UILabel()
    private let statsLabel = UILabel()
    private let statusIcon = UIImageView()
    private let statusLabel = UILabel()

    private let categoriesScroll = UIScrollView()
    private let categoriesStack = UIStackView()
    private let monthsTitleRow = UIStackView()
    private let monthsCountLabel = UILabel()
    private let monthsStack = UIStackView()
    private let emptyCard = CardView(radius: 24)

    private let bottomStack = UIStackView()
    private let selectionPill = SelectionPill()
    private let deleteButton = GradientPillButton(title: L("Supprimer"), symbol: "trash.fill")
    private let quickButton = GradientPillButton(title: L("Tout balayer"), symbol: "hand.draw.fill")

    private var categoryModels: [CategoryModel] = []
    private var categoryCards: [SwipeCategoryCard] = []
    private var monthModels: [MonthModel] = []
    private var monthRows: [MonthRowCard] = []
    private var thumbnailRequests: [PHImageRequestID] = []
    private var sortOrder: SortOrder = .recent
    private var needsRefresh = false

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

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if presentedViewController != nil { needsRefresh = true }
    }

    deinit {
        cancelThumbnailRequests()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Disposition

    private func setupLayout() {
        view.addSubview(glowView)
        glowView.translatesAutoresizingMaskIntoConstraints = false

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
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        // Largeur de lecture confortable sur iPad, pleine largeur sur iPhone.
        let fullWidth = contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        fullWidth.priority = UILayoutPriority(750)
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            contentStack.centerXAnchor.constraint(equalTo: scrollView.frameLayoutGuide.centerXAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            fullWidth
        ])

        // Barre du haut : pastille logo + bouton tri.
        let mark = AppIconTileView(size: 42, image: PurioAssets.logo, symbol: "sparkles")
        let spacer = UIView()
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        sortButton.translatesAutoresizingMaskIntoConstraints = false
        sortButton.backgroundColor = ThemeManager.shared.elevatedCardColor
        sortButton.layer.cornerRadius = 21
        sortButton.layer.cornerCurve = .continuous
        sortButton.layer.borderWidth = 0.7
        sortButton.layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        sortButton.layer.shadowOpacity = 1
        sortButton.layer.shadowRadius = 10
        sortButton.layer.shadowOffset = CGSize(width: 0, height: 4)
        sortButton.tintColor = .label
        sortButton.setImage(UIImage(systemName: "arrow.up.arrow.down",
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)),
                            for: .normal)
        sortButton.accessibilityLabel = L("Trier les mois")
        sortButton.addAction(UIAction { [weak self] _ in self?.sortTapped() }, for: .touchUpInside)
        addPressAnimation(to: sortButton)

        let topRow = UIStackView(arrangedSubviews: [mark, spacer, sortButton])
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 10
        contentStack.addArrangedSubview(topRow)
        contentStack.setCustomSpacing(12, after: topRow)

        NSLayoutConstraint.activate([
            topRow.heightAnchor.constraint(equalToConstant: 44),
            mark.widthAnchor.constraint(equalToConstant: 42),
            mark.heightAnchor.constraint(equalToConstant: 42),
            sortButton.widthAnchor.constraint(equalToConstant: 42),
            sortButton.heightAnchor.constraint(equalToConstant: 42)
        ])

        // Titre + statistiques + état.
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 34, weight: .bold, textStyle: .largeTitle)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = L("Balayage")
        titleLabel.numberOfLines = 0

        statsLabel.translatesAutoresizingMaskIntoConstraints = false
        statsLabel.font = .preferredFont(forTextStyle: .subheadline)
        statsLabel.adjustsFontForContentSizeCategory = true
        statsLabel.textColor = .secondaryLabel
        statsLabel.numberOfLines = 0
        statsLabel.text = L("Chargement de la photothèque…")

        statusIcon.translatesAutoresizingMaskIntoConstraints = false
        statusIcon.contentMode = .center
        statusIcon.setContentHuggingPriority(.required, for: .horizontal)
        statusIcon.setContentCompressionResistancePriority(.required, for: .horizontal)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .subheadline)
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = .secondaryLabel
        statusLabel.numberOfLines = 0

        let statusRow = UIStackView(arrangedSubviews: [statusIcon, statusLabel])
        statusRow.translatesAutoresizingMaskIntoConstraints = false
        statusRow.axis = .horizontal
        statusRow.alignment = .center
        statusRow.spacing = 6

        let header = UIStackView(arrangedSubviews: [titleLabel, statsLabel, statusRow])
        header.translatesAutoresizingMaskIntoConstraints = false
        header.axis = .vertical
        header.alignment = .leading
        header.spacing = 4
        header.setCustomSpacing(6, after: statsLabel)
        contentStack.addArrangedSubview(header)
        contentStack.setCustomSpacing(18, after: header)

        // Carrousel de catégories.
        categoriesScroll.translatesAutoresizingMaskIntoConstraints = false
        categoriesScroll.showsHorizontalScrollIndicator = false
        categoriesScroll.alwaysBounceHorizontal = true
        categoriesScroll.clipsToBounds = false

        categoriesStack.translatesAutoresizingMaskIntoConstraints = false
        categoriesStack.axis = .horizontal
        categoriesStack.spacing = 12
        categoriesStack.alignment = .top
        categoriesScroll.addSubview(categoriesStack)

        NSLayoutConstraint.activate([
            categoriesStack.topAnchor.constraint(equalTo: categoriesScroll.contentLayoutGuide.topAnchor, constant: 4),
            categoriesStack.bottomAnchor.constraint(equalTo: categoriesScroll.contentLayoutGuide.bottomAnchor, constant: -10),
            categoriesStack.leadingAnchor.constraint(equalTo: categoriesScroll.contentLayoutGuide.leadingAnchor),
            categoriesStack.trailingAnchor.constraint(equalTo: categoriesScroll.contentLayoutGuide.trailingAnchor),
            categoriesStack.heightAnchor.constraint(equalTo: categoriesScroll.frameLayoutGuide.heightAnchor, constant: -14),
            categoriesScroll.heightAnchor.constraint(equalToConstant: 204)
        ])
        contentStack.addArrangedSubview(categoriesScroll)

        // Carte vide (aucune photo).
        let emptyBadge = IconBadgeView(symbol: "photo.on.rectangle.angled", tint: ThemeManager.shared.accentColor, size: 58)
        let emptyTitle = UILabel()
        emptyTitle.font = ThemeManager.roundedScaledFont(size: 20, weight: .bold, textStyle: .title3)
        emptyTitle.adjustsFontForContentSizeCategory = true
        emptyTitle.textColor = .label
        emptyTitle.textAlignment = .center
        emptyTitle.numberOfLines = 0
        emptyTitle.text = L("Aucune photo ni vidéo")
        let emptyMessage = UILabel()
        emptyMessage.font = .preferredFont(forTextStyle: .subheadline)
        emptyMessage.adjustsFontForContentSizeCategory = true
        emptyMessage.textColor = .secondaryLabel
        emptyMessage.textAlignment = .center
        emptyMessage.numberOfLines = 0
        emptyMessage.text = L("Aucun élément ne correspond dans votre photothèque.")
        let emptyStack = UIStackView(arrangedSubviews: [emptyBadge, emptyTitle, emptyMessage])
        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStack.axis = .vertical
        emptyStack.alignment = .center
        emptyStack.spacing = 10
        emptyCard.addSubview(emptyStack)
        NSLayoutConstraint.activate([
            emptyStack.topAnchor.constraint(equalTo: emptyCard.topAnchor, constant: 26),
            emptyStack.bottomAnchor.constraint(equalTo: emptyCard.bottomAnchor, constant: -26),
            emptyStack.leadingAnchor.constraint(equalTo: emptyCard.leadingAnchor, constant: 20),
            emptyStack.trailingAnchor.constraint(equalTo: emptyCard.trailingAnchor, constant: -20)
        ])
        emptyCard.isHidden = true
        contentStack.addArrangedSubview(emptyCard)

        // Titre de la liste des mois.
        let monthsTitle = UIFactory.sectionLabel(L("Par mois"))
        monthsTitle.setContentHuggingPriority(.defaultLow, for: .horizontal)
        monthsCountLabel.translatesAutoresizingMaskIntoConstraints = false
        monthsCountLabel.font = .preferredFont(forTextStyle: .footnote)
        monthsCountLabel.adjustsFontForContentSizeCategory = true
        monthsCountLabel.textColor = .secondaryLabel
        monthsCountLabel.setContentHuggingPriority(.required, for: .horizontal)
        monthsCountLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        monthsTitleRow.translatesAutoresizingMaskIntoConstraints = false
        monthsTitleRow.axis = .horizontal
        monthsTitleRow.alignment = .firstBaseline
        monthsTitleRow.spacing = 8
        monthsTitleRow.addArrangedSubview(monthsTitle)
        monthsTitleRow.addArrangedSubview(monthsCountLabel)
        contentStack.addArrangedSubview(monthsTitleRow)
        contentStack.setCustomSpacing(10, after: monthsTitleRow)

        monthsStack.translatesAutoresizingMaskIntoConstraints = false
        monthsStack.axis = .vertical
        monthsStack.spacing = 10
        contentStack.addArrangedSubview(monthsStack)

        // Barre flottante du bas.
        bottomStack.translatesAutoresizingMaskIntoConstraints = false
        bottomStack.axis = .horizontal
        bottomStack.spacing = 10
        bottomStack.alignment = .fill
        bottomStack.distribution = .fill
        selectionPill.setContentHuggingPriority(.defaultLow, for: .horizontal)
        quickButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
        deleteButton.setContentHuggingPriority(.required, for: .horizontal)
        deleteButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        selectionPill.addAction(UIAction { [weak self] _ in self?.openDeleteList() }, for: .touchUpInside)
        deleteButton.addAction(UIAction { [weak self] _ in self?.deleteTapped() }, for: .touchUpInside)
        quickButton.addAction(UIAction { [weak self] _ in self?.quickSwipeTapped() }, for: .touchUpInside)
        bottomStack.addArrangedSubview(selectionPill)
        bottomStack.addArrangedSubview(deleteButton)
        bottomStack.addArrangedSubview(quickButton)
        view.addSubview(bottomStack)

        let bottomFullWidth = bottomStack.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32)
        bottomFullWidth.priority = UILayoutPriority(750)
        let deleteWidth = deleteButton.widthAnchor.constraint(equalToConstant: 136)
        deleteWidth.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            bottomStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            bottomStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            bottomStack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            bottomStack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),
            bottomStack.widthAnchor.constraint(lessThanOrEqualToConstant: 680),
            bottomStack.heightAnchor.constraint(equalToConstant: 56),
            bottomFullWidth,
            deleteWidth
        ])
    }

    private func addPressAnimation(to button: UIButton) {
        let down = UIAction { [weak button] _ in
            guard let button = button, ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                button.transform = CGAffineTransform(scaleX: 0.93, y: 0.93)
            }
        }
        let up = UIAction { [weak button] _ in
            guard let button = button, ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.62, initialSpringVelocity: 0.5,
                           options: [.beginFromCurrentState, .allowUserInteraction]) {
                button.transform = .identity
            }
        }
        button.addAction(down, for: .touchDown)
        button.addAction(up, for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
    }

    // MARK: - Rafraîchissement

    private func cancelThumbnailRequests() {
        let service = PhotoLibraryService.shared
        for request in thumbnailRequests {
            service.cancelImageRequest(request)
        }
        thumbnailRequests.removeAll()
    }

    private func refreshAll() {
        let library = PhotoLibraryService.shared
        let store = LibraryStore.shared
        guard library.isLoaded else {
            statsLabel.text = L("Chargement de la photothèque…")
            statusIcon.image = UIImage(systemName: "clock",
                                       withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
            statusIcon.tintColor = .secondaryLabel
            statusLabel.text = L("Chargement de la photothèque…")
            categoriesScroll.isHidden = true
            monthsTitleRow.isHidden = true
            monthsStack.isHidden = true
            emptyCard.isHidden = true
            refreshBottomBar()
            if !library.isLoading {
                library.refresh { [weak self] in self?.refreshAll() }
            }
            return
        }

        let all = library.items
        let decided = store.keptIDs.union(store.pendingDeleteIDs)
        let bytes = all.reduce(Int64(0)) { $0 + $1.fileSize }

        statsLabel.text = all.isEmpty
            ? L("Aucune photo ni vidéo")
            : "\(LCount("%d élément", "%d éléments", all.count)) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"

        let visible = all.filter { !store.isExcluded($0.id) }
        if all.isEmpty {
            statusIcon.image = UIImage(systemName: "exclamationmark.circle.fill",
                                       withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
            statusIcon.tintColor = .secondaryLabel
            statusLabel.text = L("Aucune photo ni vidéo")
        } else if visible.isEmpty {
            statusIcon.image = UIImage(systemName: "checkmark.circle.fill",
                                       withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
            statusIcon.tintColor = ThemeManager.shared.successColor
            statusLabel.text = L("Tout est trié !")
        } else {
            statusIcon.image = UIImage(systemName: "checkmark.circle.fill",
                                       withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
            statusIcon.tintColor = ThemeManager.shared.accentColor
            statusLabel.text = L("Prêt à balayer")
        }

        emptyCard.isHidden = !all.isEmpty
        categoriesScroll.isHidden = all.isEmpty
        monthsTitleRow.isHidden = all.isEmpty
        monthsStack.isHidden = all.isEmpty

        cancelThumbnailRequests()
        rebuildCategories(all: all, decided: decided)
        reloadMonths(all: all, decided: decided)
        refreshBottomBar()
    }

    private func refreshBottomBar() {
        let store = LibraryStore.shared
        let pendingIDs = store.pendingDeleteIDs
        let pendingItems = PhotoLibraryService.shared.items.filter { pendingIDs.contains($0.id) }
        let bytes = pendingItems.reduce(Int64(0)) { $0 + $1.fileSize }
        let hasPending = !pendingIDs.isEmpty
        selectionPill.isHidden = !hasPending
        deleteButton.isHidden = !hasPending
        quickButton.isHidden = hasPending
        if hasPending {
            selectionPill.setContent(count: pendingIDs.count, bytes: bytes)
        }
        quickButton.isEnabled = !PhotoLibraryService.shared.items.filter { !store.isExcluded($0.id) }.isEmpty
    }

    // MARK: - Catégories

    private func currentDayMonth() -> DayMonth {
        let comps = Calendar.current.dateComponents([.day, .month], from: Date())
        return DayMonth.clamped(day: comps.day ?? 1, month: comps.month ?? 1)
    }

    private func percentText(_ done: Int, _ total: Int) -> String {
        guard total > 0 else { return "" }
        let percent = Int((Double(done) / Double(total) * 100).rounded())
        return LF("%d %% trié", percent)
    }

    private func rebuildCategories(all: [MediaItem], decided: Set<String>) {
        let store = LibraryStore.shared
        let visible = all.filter { !store.isExcluded($0.id) }
        let visiblePhotos = visible.filter { !$0.isVideo }
        let visibleVideos = visible.filter { $0.isVideo }
        let visibleScreenshots = visible.filter { $0.isScreenshot }
        let visibleLive = visible.filter { $0.isLivePhoto }
        let keptItems = all.filter { store.keptIDs.contains($0.id) }.sorted { $0.sortDate > $1.sortDate }
        let today = currentDayMonth()
        let sameDayAll = all.filter { item in
            guard let date = item.creationDate else { return false }
            return today.matches(date)
        }
        // La plage est choisie par l'utilisateur au toucher : aucun aperçu
        // préréglé, donc pas de compteur ni de progression trompeurs.
        let rangeAll: [MediaItem] = []

        func category(_ key: String, _ title: String, _ symbol: String,
                      allItems: [MediaItem], swipeItems: [MediaItem],
                      action: CategoryAction) -> CategoryModel {
            let done = allItems.reduce(0) { $0 + (decided.contains($1.id) ? 1 : 0) }
            let thumb = allItems.first(where: { !$0.isVideo })?.id ?? allItems.first?.id
            return CategoryModel(key: key, title: title, symbol: symbol, count: swipeItems.count,
                                 total: allItems.count, done: done, thumbID: thumb, action: action)
        }

        categoryModels = [
            category("all", L("Aléatoire"), "shuffle",
                     allItems: all, swipeItems: visible,
                     action: .swipe(items: visible, shuffle: true, filterExcluded: true, mode: .normal)),
            category("photos", L("Photos"), "photo.fill",
                     allItems: all.filter { !$0.isVideo }, swipeItems: visiblePhotos,
                     action: .swipe(items: visiblePhotos, shuffle: true, filterExcluded: true, mode: .normal)),
            category("videos", L("Vidéos"), "video.fill",
                     allItems: all.filter { $0.isVideo }, swipeItems: visibleVideos,
                     action: .swipe(items: visibleVideos, shuffle: false, filterExcluded: true, mode: .normal)),
            category("screenshots", L("Captures"), "camera.fill",
                     allItems: all.filter { $0.isScreenshot }, swipeItems: visibleScreenshots,
                     action: .swipe(items: visibleScreenshots, shuffle: false, filterExcluded: true, mode: .normal)),
            category("live", L("Live"), "livephoto",
                     allItems: all.filter { $0.isLivePhoto }, swipeItems: visibleLive,
                     action: .swipe(items: visibleLive, shuffle: false, filterExcluded: true, mode: .normal)),
            category("kept", L("Gardées"), "heart.fill",
                     allItems: keptItems, swipeItems: keptItems,
                     action: .swipe(items: keptItems, shuffle: false, filterExcluded: false, mode: .reviewKept)),
            category("sameday", L("Même jour"), "sun.max.fill",
                     allItems: sameDayAll, swipeItems: sameDayAll.filter { !store.isExcluded($0.id) },
                     action: .pickSameDay),
            category("range", L("Plage"), "arrow.left.and.right",
                     allItems: rangeAll, swipeItems: rangeAll.filter { !store.isExcluded($0.id) },
                     action: .pickRange)
        ]

        categoriesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        categoryCards.removeAll()
        for model in categoryModels {
            let card = SwipeCategoryCard()
            let fraction: CGFloat = model.total > 0 ? CGFloat(model.done) / CGFloat(model.total) : 0
            card.configure(title: model.title, symbol: model.symbol, count: model.count,
                           progress: fraction, percentText: percentText(model.done, model.total))
            card.addAction(UIAction { [weak self] _ in self?.categoryTapped(model.key) }, for: .touchUpInside)
            categoriesStack.addArrangedSubview(card)
            categoryCards.append(card)
            NSLayoutConstraint.activate([
                card.widthAnchor.constraint(equalToConstant: 154),
                card.heightAnchor.constraint(equalToConstant: 186)
            ])
            requestThumbnail(for: card, itemID: model.thumbID, targetSize: CGSize(width: 340, height: 420))
        }
    }

    private func categoryTapped(_ key: String) {
        guard let model = categoryModels.first(where: { $0.key == key }) else { return }
        switch model.action {
        case .swipe(let items, let shuffle, let filterExcluded, let mode):
            switch mode {
            case .reviewKept:
                launchSwipe(items: items, title: L("Révision des gardées"), shuffle: shuffle,
                            filterExcluded: filterExcluded, mode: .reviewKept)
            case .normal:
                launchSwipe(items: items, title: model.title, shuffle: shuffle,
                            filterExcluded: filterExcluded, mode: .normal)
            }
        case .pickSameDay:
            pickSameDay()
        case .pickRange:
            pickRange()
        }
    }

    private func pickSameDay() {
        guard presentedViewController == nil else { return }
        ThemeManager.shared.selectionHaptic()
        let today = currentDayMonth()
        let picker = DayMonthPickerViewController(mode: .single, start: today, end: today) { [weak self] start, _ in
            guard let self = self else { return }
            let items = PhotoLibraryService.shared.items.filter { item in
                guard let date = item.creationDate else { return false }
                return start.matches(date)
            }
            self.launchSwipe(items: items, title: "\(L("Même jour")) · \(start.text)",
                            shuffle: true, filterExcluded: true, mode: .normal)
        }
        present(picker, animated: true)
    }

    private func pickRange() {
        guard presentedViewController == nil else { return }
        ThemeManager.shared.selectionHaptic()
        let today = currentDayMonth()
        let picker = DayMonthPickerViewController(mode: .range, start: today, end: today) { [weak self] start, end in
            guard let self = self else { return }
            let items = PhotoLibraryService.shared.items.filter { item in
                guard let date = item.creationDate else { return false }
                return DayMonth.isBetween(date, start: start, end: end)
            }
            let detail = LF("du %@ au %@ · toutes les années", start.text, end.text)
            self.launchSwipe(items: items, title: "\(L("Plage")) · \(detail)",
                            shuffle: true, filterExcluded: true, mode: .normal)
        }
        present(picker, animated: true)
    }

    private func launchSwipe(items: [MediaItem], title: String, shuffle: Bool,
                             filterExcluded: Bool, mode: SwipeViewController.Mode,
                             monthKey: Int? = nil) {
        var list = filterExcluded ? items.filter { !LibraryStore.shared.isExcluded($0.id) } : items
        guard !list.isEmpty else {
            Toast.show(L("Aucun élément ne correspond dans votre photothèque."), in: view)
            return
        }
        guard presentedViewController == nil else { return }
        ThemeManager.shared.selectionHaptic()
        if shuffle { list.shuffle() }
        let controller = SwipeViewController(items: list, mode: mode, sessionTitle: title)
        if let monthKey = monthKey {
            let neighbors = monthNeighbors(of: monthKey)
            controller.monthNavigation = SwipeViewController.MonthNavigation(
                previousKey: neighbors.previous,
                nextKey: neighbors.next) { [weak self] key in
                    self?.openMonthAfterSwipe(key)
                }
        }
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    /// Mois voisins dans l'ordre de la liste de l'app (du plus récent au plus
    /// ancien) : « suivant » = mois plus ancien (décembre → novembre),
    /// « précédent » = mois plus récent, seulement s'ils existent.
    private func monthNeighbors(of key: Int) -> (previous: Int?, next: Int?) {
        let keys = PhotoAnalyzer.months(in: PhotoLibraryService.shared.items).map { $0.key }
        guard let index = keys.firstIndex(of: key) else { return (nil, nil) }
        let previous = index > 0 ? keys[index - 1] : nil
        let next = index + 1 < keys.count ? keys[index + 1] : nil
        return (previous, next)
    }

    /// Après un balayage terminé, ouvre le mois voisin demandé avec l'état
    /// des listes à jour (éléments gardés et à supprimer exclus).
    private func openMonthAfterSwipe(_ key: Int) {
        needsRefresh = false
        refreshAll()
        openMonth(key)
    }

    // MARK: - Mois

    private func reloadMonths(all: [MediaItem], decided: Set<String>) {
        monthsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        monthRows.removeAll()
        monthModels.removeAll()

        let store = LibraryStore.shared
        var byMonth: [Int: [MediaItem]] = [:]
        for item in all {
            guard let key = item.monthKey else { continue }
            byMonth[key, default: []].append(item)
        }

        var months = PhotoAnalyzer.months(in: all)
        switch sortOrder {
        case .recent:
            break
        case .oldest:
            months.reverse()
        case .largest:
            months.sort { lhs, rhs in
                if lhs.bytes != rhs.bytes { return lhs.bytes > rhs.bytes }
                return lhs.key > rhs.key
            }
        }

        for month in months {
            let items = byMonth[month.key] ?? []
            guard !items.isEmpty else { continue }
            let sortedCount = items.reduce(0) { $0 + (decided.contains($1.id) ? 1 : 0) }
            let untriaged = items.filter { !store.isExcluded($0.id) }
            let raw = Localizer.shared.monthYearText(year: month.year, month: month.month)
            let title = raw.isEmpty ? "\(month.month)/\(month.year)" : String(raw.prefix(1)).uppercased() + String(raw.dropFirst())
            let thumb = items.first(where: { !$0.isVideo })?.id ?? items.first?.id
            let model = MonthModel(key: month.key, title: title, total: items.count, sorted: sortedCount,
                                   bytes: month.bytes, thumbID: thumb, items: items, untriaged: untriaged)
            monthModels.append(model)

            let row = MonthRowCard()
            row.setContent(title: model.title,
                           subtitle: LF("%d sur %d triés", model.sorted, model.total),
                           progress: model.total > 0 ? CGFloat(model.sorted) / CGFloat(model.total) : 0)
            row.addAction(UIAction { [weak self] _ in self?.monthTapped(model.key) }, for: .touchUpInside)
            monthsStack.addArrangedSubview(row)
            monthRows.append(row)
            requestThumbnail(for: row, itemID: model.thumbID, targetSize: CGSize(width: 180, height: 180))
        }

        monthsCountLabel.text = LCount("%d mois", "%d mois", monthModels.count)
    }

    private func monthTapped(_ key: Int) {
        openMonth(key)
    }

    /// Ouvre un mois : balayage des éléments restants, ou grille de révision
    /// si tout le mois est déjà trié.
    private func openMonth(_ key: Int) {
        guard let model = monthModels.first(where: { $0.key == key }) else { return }
        if !model.untriaged.isEmpty {
            launchSwipe(items: model.untriaged, title: model.title, shuffle: false,
                        filterExcluded: true, mode: .normal, monthKey: key)
            return
        }
        // Tout le mois est trié : grille de révision (voir, remettre, retirer).
        guard presentedViewController == nil, !model.items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        let groups = [PhotoAnalyzer.Group(items: model.items, preselectedIDs: [])]
        let grid = ReviewGridViewController(title: model.title, symbol: "calendar",
                                            groups: groups, showsGroupHeaders: false)
        if let nav = navigationController {
            nav.pushViewController(grid, animated: true)
        } else {
            let nav = UINavigationController(rootViewController: grid)
            present(nav, animated: true)
        }
    }

    private func sortTapped() {
        ThemeManager.shared.selectionHaptic()
        sortOrder = sortOrder.next
        sortButton.accessibilityValue = sortOrder.label
        Toast.show(sortOrder.label, in: view)
        guard PhotoLibraryService.shared.isLoaded else { return }
        let store = LibraryStore.shared
        let all = PhotoLibraryService.shared.items
        let decided = store.keptIDs.union(store.pendingDeleteIDs)
        cancelThumbnailRequests()
        reloadMonths(all: all, decided: decided)
    }

    // MARK: - Vignettes

    private func requestThumbnail(for card: SwipeCategoryCard, itemID: String?, targetSize: CGSize) {
        guard let itemID = itemID else { return }
        if let request = PhotoLibraryService.shared.requestImage(for: itemID, targetSize: targetSize, completion: { [weak card] image, _ in
            guard let image = image else { return }
            card?.setImage(image)
        }) {
            thumbnailRequests.append(request)
        }
    }

    private func requestThumbnail(for row: MonthRowCard, itemID: String?, targetSize: CGSize) {
        guard let itemID = itemID else { return }
        if let request = PhotoLibraryService.shared.requestImage(for: itemID, targetSize: targetSize, completion: { [weak row] image, _ in
            guard let image = image else { return }
            row?.setImage(image)
        }) {
            thumbnailRequests.append(request)
        }
    }

    // MARK: - Barre du bas : suppression et balayage rapide

    private func openDeleteList() {
        guard presentedViewController == nil else { return }
        ThemeManager.shared.selectionHaptic()
        NotificationCenter.default.post(name: .openDeleteListRequested, object: nil)
    }

    private func quickSwipeTapped() {
        let visible = PhotoLibraryService.shared.items.filter { !LibraryStore.shared.isExcluded($0.id) }
        launchSwipe(items: visible, title: L("Aléatoire"), shuffle: true, filterExcluded: true, mode: .normal)
    }

    private func deleteTapped() {
        let ids = Array(LibraryStore.shared.pendingDeleteIDs)
        guard !ids.isEmpty, presentedViewController == nil else { return }
        ThemeManager.shared.haptic(.medium)
        let items = PhotoLibraryService.shared.items.filter { ids.contains($0.id) }
        let bytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        let sizeText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        let title = LCount("Supprimer %d élément ?", "Supprimer %d éléments ?", ids.count)
        let message = "\(L("Ils seront placés dans « Supprimées récemment » pendant 30 jours."))\n\(LCount("%d élément", "%d éléments", ids.count)) · \(sizeText)"
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L("Annuler"), style: .cancel))
        alert.addAction(UIAlertAction(title: L("Supprimer"), style: .destructive) { [weak self] _ in
            self?.performDelete(ids: ids)
        })
        present(alert, animated: true)
    }

    private func performDelete(ids: [String]) {
        let overlay = ProgressOverlay.show(in: view, title: L("Suppression en cours…"), detail: nil, cancellable: false)
        PhotoLibraryService.shared.delete(ids: ids) { [weak self] success, freed, count in
            overlay.dismiss()
            guard let self = self else { return }
            if success {
                ThemeManager.shared.notificationHaptic(.success)
                let sizeText = ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)
                let message = "\(LCount("%d élément supprimé", "%d éléments supprimés", count)) · \(sizeText) \(L("libérés"))"
                Toast.show(message, in: self.view)
            } else {
                let alert = UIAlertController(title: L("Suppression impossible"),
                                              message: L("iOS n'a pas pu supprimer ces éléments. Réessayez."),
                                              preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: L("OK"), style: .default))
                self.present(alert, animated: true)
            }
            self.refreshAll()
        }
    }

    // MARK: - Thème et notifications

    func applyTheme() {
        glowView.applyTheme()
        sortButton.layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        sortButton.layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        titleLabel.textColor = .label
        statsLabel.textColor = .secondaryLabel
        monthsCountLabel.textColor = .secondaryLabel
        categoryCards.forEach { $0.applyTheme() }
        monthRows.forEach { $0.applyTheme() }
        selectionPill.applyTheme()
        deleteButton.applyTheme()
        quickButton.applyTheme()
        updateStatusIconTint()
    }

    /// Couleur de l'icône d'état selon le thème courant, sans reconstruire les cartes.
    private func updateStatusIconTint() {
        let library = PhotoLibraryService.shared
        guard library.isLoaded, !library.items.isEmpty else { return }
        let store = LibraryStore.shared
        let visible = library.items.filter { !store.isExcluded($0.id) }
        statusIcon.tintColor = visible.isEmpty ? ThemeManager.shared.successColor : ThemeManager.shared.accentColor
    }

    @objc private func handleChange() {
        if presentedViewController != nil {
            needsRefresh = true
            return
        }
        refreshAll()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if needsRefresh {
            needsRefresh = false
            refreshAll()
        }
    }
}

// MARK: - Carte de catégorie (carrousel)

private final class SwipeCategoryCard: UIControl {

    private let imageView = UIImageView()
    private let dimView = UIView()
    private let shadeLayer = CAGradientLayer()
    private let iconWrap = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let countLabel = UILabel()
    private let ring = ProgressRingView(lineWidth: 3.5, fillWhenComplete: false)
    private var ringProgress: CGFloat = 0

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 24
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        backgroundColor = ThemeManager.shared.fillColor

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.alpha = 0
        addSubview(imageView)

        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.26)
        dimView.isUserInteractionEnabled = false
        addSubview(dimView)

        shadeLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        shadeLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        shadeLayer.colors = [
            UIColor.clear.cgColor,
            UIColor.black.withAlphaComponent(0.12).cgColor,
            UIColor.black.withAlphaComponent(0.78).cgColor
        ]
        layer.addSublayer(shadeLayer)

        iconWrap.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.backgroundColor = UIColor.black.withAlphaComponent(0.28)
        iconWrap.layer.cornerRadius = 15
        iconWrap.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        iconView.tintColor = .white
        iconView.image = UIImage(systemName: "sparkles",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
        iconWrap.addSubview(iconView)
        addSubview(iconWrap)

        addSubview(ring)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 16.5, weight: .bold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 2
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        addSubview(titleLabel)

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = ThemeManager.roundedScaledFont(size: 12.5, weight: .semibold, textStyle: .caption1)
        countLabel.adjustsFontForContentSizeCategory = true
        countLabel.textColor = UIColor.white.withAlphaComponent(0.86)
        countLabel.numberOfLines = 1
        countLabel.adjustsFontSizeToFitWidth = true
        countLabel.minimumScaleFactor = 0.8
        addSubview(countLabel)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),

            dimView.topAnchor.constraint(equalTo: topAnchor),
            dimView.bottomAnchor.constraint(equalTo: bottomAnchor),
            dimView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: trailingAnchor),

            iconWrap.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            iconWrap.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            iconWrap.widthAnchor.constraint(equalToConstant: 30),
            iconWrap.heightAnchor.constraint(equalToConstant: 30),
            iconView.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),

            ring.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            ring.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            ring.widthAnchor.constraint(equalToConstant: 30),
            ring.heightAnchor.constraint(equalToConstant: 30),

            countLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 13),
            countLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13),
            countLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -13),

            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 13),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13),
            titleLabel.bottomAnchor.constraint(equalTo: countLabel.topAnchor, constant: -1)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        shadeLayer.frame = bounds
        layer.shadowPath = nil
    }

    func setImage(_ image: UIImage) {
        imageView.image = image
        if imageView.alpha == 0 {
            UIView.animate(withDuration: 0.25, delay: 0, options: [.allowUserInteraction]) {
                self.imageView.alpha = 1
            }
        }
        imageView.alpha = 1
    }

    func configure(title: String, symbol: String, count: Int, progress: CGFloat, percentText: String) {
        ringProgress = progress
        titleLabel.text = title
        iconView.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
            ?? UIImage(systemName: "sparkles", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
        let formatted = NumberFormatter.localizedString(from: NSNumber(value: count), number: .decimal)
        countLabel.text = formatted
        ring.setProgress(progress, trackColor: UIColor.white.withAlphaComponent(0.34), color: .white)
        accessibilityLabel = "\(title), \(LCount("%d élément", "%d éléments", count))"
        accessibilityValue = percentText
        applyTheme()
    }

    func applyTheme() {
        layer.borderWidth = 0.7
        layer.borderColor = UIColor.white.withAlphaComponent(0.14).cgColor
        ring.setProgress(ringProgress, trackColor: UIColor.white.withAlphaComponent(0.34), color: .white)
    }

    override var isHighlighted: Bool {
        didSet {
            guard ThemeManager.shared.animationsEnabled else {
                alpha = isHighlighted ? 0.82 : 1
                return
            }
            UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.955, y: 0.955) : .identity
            }
        }
    }
}

// MARK: - Ligne de mois

private final class MonthRowCard: UIControl {

    private let thumbView = UIImageView()
    private let thumbBackground = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let ring = ProgressRingView(lineWidth: 4.5, fillWhenComplete: true)
    private var ringProgress: CGFloat = 0

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 22
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7
        layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        layer.shadowOpacity = 1
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: 6)

        thumbBackground.translatesAutoresizingMaskIntoConstraints = false
        thumbBackground.backgroundColor = ThemeManager.shared.fillColor
        thumbBackground.layer.cornerRadius = 15
        thumbBackground.layer.cornerCurve = .continuous
        thumbBackground.clipsToBounds = true
        thumbBackground.isUserInteractionEnabled = false
        addSubview(thumbBackground)

        thumbView.translatesAutoresizingMaskIntoConstraints = false
        thumbView.contentMode = .scaleAspectFill
        thumbView.clipsToBounds = true
        thumbBackground.addSubview(thumbView)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 18, weight: .bold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 2
        addSubview(titleLabel)

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.numberOfLines = 0
        addSubview(subtitleLabel)

        addSubview(ring)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 86),

            thumbBackground.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            thumbBackground.centerYAnchor.constraint(equalTo: centerYAnchor),
            thumbBackground.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 12),
            thumbBackground.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -12),
            thumbBackground.widthAnchor.constraint(equalToConstant: 58),
            thumbBackground.heightAnchor.constraint(equalToConstant: 58),
            thumbView.topAnchor.constraint(equalTo: thumbBackground.topAnchor),
            thumbView.bottomAnchor.constraint(equalTo: thumbBackground.bottomAnchor),
            thumbView.leadingAnchor.constraint(equalTo: thumbBackground.leadingAnchor),
            thumbView.trailingAnchor.constraint(equalTo: thumbBackground.trailingAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: thumbBackground.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: ring.leadingAnchor, constant: -10),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 14),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 1),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -14),

            ring.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            ring.centerYAnchor.constraint(equalTo: centerYAnchor),
            ring.widthAnchor.constraint(equalToConstant: 44),
            ring.heightAnchor.constraint(equalToConstant: 44)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = ThemeManager.shared.shadowColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
        thumbBackground.backgroundColor = ThemeManager.shared.fillColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    func setImage(_ image: UIImage) {
        thumbView.image = image
    }

    func setContent(title: String, subtitle: String, progress: CGFloat) {
        ringProgress = progress
        titleLabel.text = title
        subtitleLabel.text = subtitle
        let complete = progress >= 0.999
        let theme = ThemeManager.shared
        ring.setProgress(progress,
                         trackColor: theme.fillColor.resolvedColor(with: traitCollection),
                         color: theme.accentColor)
        accessibilityLabel = "\(title), \(subtitle)"
        accessibilityValue = complete ? L("Trié") : nil
        applyTheme()
    }

    func applyTheme() {
        let theme = ThemeManager.shared
        titleLabel.textColor = .label
        ring.setProgress(ringProgress,
                         trackColor: theme.fillColor.resolvedColor(with: traitCollection),
                         color: theme.accentColor)
    }

    override var isHighlighted: Bool {
        didSet {
            guard ThemeManager.shared.animationsEnabled else {
                alpha = isHighlighted ? 0.82 : 1
                return
            }
            UIView.animate(withDuration: 0.15, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.98, y: 0.98) : .identity
            }
        }
    }
}

// MARK: - Anneau de progression

private final class ProgressRingView: UIView {

    private let trackLayer = CAShapeLayer()
    private let arcLayer = CAShapeLayer()
    private let checkView = UIImageView()
    private let lineWidth: CGFloat
    private let fillWhenComplete: Bool
    private var value: CGFloat = 0

    init(lineWidth: CGFloat = 4, fillWhenComplete: Bool = false) {
        self.lineWidth = lineWidth
        self.fillWhenComplete = fillWhenComplete
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        backgroundColor = .clear

        for shape in [trackLayer, arcLayer] {
            shape.fillColor = UIColor.clear.cgColor
            shape.lineWidth = lineWidth
            shape.lineCap = .round
            layer.addSublayer(shape)
        }
        checkView.contentMode = .center
        checkView.image = UIImage(systemName: "checkmark",
                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .heavy))
        checkView.isHidden = true
        addSubview(checkView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let inset = lineWidth / 2
        let rect = bounds.insetBy(dx: inset, dy: inset)
        guard rect.width > 1, rect.height > 1 else { return }
        let path = UIBezierPath(ovalIn: rect)
        trackLayer.frame = bounds
        arcLayer.frame = bounds
        trackLayer.path = path.cgPath
        arcLayer.path = path.cgPath
        trackLayer.lineWidth = lineWidth
        arcLayer.lineWidth = lineWidth
        arcLayer.strokeEnd = value
        checkView.frame = bounds
    }

    func setProgress(_ progress: CGFloat, trackColor: UIColor, color: UIColor) {
        let clamped = min(max(progress, 0), 1)
        value = clamped
        let complete = fillWhenComplete && clamped >= 0.999
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.strokeColor = (complete ? color : trackColor).cgColor
        trackLayer.fillColor = (complete ? color.cgColor : UIColor.clear.cgColor)
        arcLayer.strokeColor = color.cgColor
        arcLayer.isHidden = complete
        checkView.isHidden = !complete
        checkView.tintColor = color.readableForeground
        CATransaction.commit()
        setNeedsLayout()
    }
}

// MARK: - Bouton capsule en dégradé fluide

private final class GradientPillButton: UIControl {

    private let gradient = CAGradientLayer()
    private let iconView = UIImageView()
    private let label = UILabel()
    private let stack = UIStackView()
    private let text: String

    init(title: String, symbol: String) {
        text = title
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.shadowOffset = CGSize(width: 0, height: 6)
        layer.shadowOpacity = 0.24
        layer.shadowRadius = 12

        gradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradient.colors = ThemeManager.shared.fluidGradientColors
        layer.insertSublayer(gradient, at: 0)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        iconView.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold))
            ?? UIImage(systemName: "sparkles", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold))
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)

        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = ThemeManager.roundedScaledFont(size: 15.5, weight: .semibold, textStyle: .headline)
        label.adjustsFontForContentSizeCategory = true
        label.text = title
        label.numberOfLines = 1
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.8

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 7
        stack.isUserInteractionEnabled = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(label)
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
        gradient.cornerRadius = bounds.height / 2
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: bounds.height / 2).cgPath
    }

    override var isEnabled: Bool {
        didSet {
            alpha = isEnabled ? 1 : 0.45
            isUserInteractionEnabled = isEnabled
        }
    }

    override var isHighlighted: Bool {
        didSet {
            guard ThemeManager.shared.animationsEnabled else {
                alpha = isHighlighted ? 0.82 : (isEnabled ? 1 : 0.45)
                return
            }
            UIView.animate(withDuration: 0.14, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
            }
        }
    }

    func applyTheme() {
        let theme = ThemeManager.shared
        gradient.colors = theme.fluidGradientColors
        let fg = theme.accentForegroundColor
        label.textColor = fg
        iconView.tintColor = fg
        layer.shadowColor = theme.accentFillColor.cgColor
        accessibilityLabel = text
    }
}

// MARK: - Pastille de sélection (liste à supprimer)

private final class SelectionPill: UIControl {

    private let badge = IconBadgeView(symbol: "photo.stack.fill", tint: ThemeManager.shared.accentColor, size: 36)
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let stack = UIStackView()
    private let chevron = UIImageView()

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 28
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        layer.shadowOpacity = 1
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 5)

        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 15, weight: .semibold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.75

        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.font = .preferredFont(forTextStyle: .caption1)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = .secondaryLabel
        detailLabel.numberOfLines = 1

        let textStack = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 0
        textStack.isUserInteractionEnabled = false

        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.image = UIImage(systemName: "chevron.right",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 10
        stack.isUserInteractionEnabled = false
        stack.addArrangedSubview(badge)
        stack.addArrangedSubview(textStack)
        stack.addArrangedSubview(chevron)
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 36),
            badge.heightAnchor.constraint(equalToConstant: 36),
            chevron.widthAnchor.constraint(equalToConstant: 10)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = ThemeManager.shared.shadowColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }

    func setContent(count: Int, bytes: Int64) {
        titleLabel.text = LCount("%d sélectionné", "%d sélectionnés", count)
        detailLabel.text = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        accessibilityLabel = "\(titleLabel.text ?? ""), \(detailLabel.text ?? "")"
    }

    func applyTheme() {
        backgroundColor = ThemeManager.shared.elevatedCardColor
        badge.setTint(ThemeManager.shared.accentColor)
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.82 : 1 }
    }
}
