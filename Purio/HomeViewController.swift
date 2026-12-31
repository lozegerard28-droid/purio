//
//  HomeViewController.swift
//  Purio
//
//  Onglet « Nettoyer » : tri du jour, poids de la photothèque et outils de
//  nettoyage (doublons, similaires, captures, floues, Live, vidéos).
//  Chaque outil propose aussi un bouton « Balayer » qui lance le tri façon
//  Tinder directement sur sa liste.
//

import UIKit

final class HomeViewController: UIViewController, ThemeRefreshable {

    // MARK: - Outils

    private enum Tool: CaseIterable {
        case duplicates
        case similar
        case screenshots
        case blurry
        case live
        case videos

        var title: String {
            switch self {
            case .duplicates: return L("Doublons exacts")
            case .similar: return L("Photos similaires")
            case .screenshots: return L("Captures d'écran")
            case .blurry: return L("Photos floues")
            case .live: return L("Live Photos")
            case .videos: return L("Vidéos")
            }
        }

        var symbol: String {
            switch self {
            case .duplicates: return "doc.on.doc.fill"
            case .similar: return "square.on.square"
            case .screenshots: return "camera.fill"
            case .blurry: return "camera.filters"
            case .live: return "livephoto"
            case .videos: return "video.fill"
            }
        }
    }

    private enum AnalysisDestination {
        case review
        case swipe
    }

    private final class CancelToken {
        private let lock = NSLock()
        private var cancelled = false

        func cancel() {
            lock.lock()
            cancelled = true
            lock.unlock()
        }

        var isCancelled: Bool {
            lock.lock()
            defer { lock.unlock() }
            return cancelled
        }
    }

    // MARK: - Vues

    private let glowView = BackgroundGlowView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let sizeLabel = UILabel()
    private let countLabel = UILabel()
    private var photosPill: PillTagView?
    private var videosPill: PillTagView?
    private var storageBadge: IconBadgeView?
    private var limitedCard: LimitedAccessCard?
    private var toolCards: [Tool: ToolCardView] = [:]
    private let dailyCard = DailyHeroCard()

    // MARK: - Analyse

    private var similarCache: [PhotoAnalyzer.Group]?
    private var blurryCache: [MediaItem]?
    private var latestDuplicateGroups: [PhotoAnalyzer.Group] = []
    private let analysisQueue = DispatchQueue(label: "com.anonymousdev-1.purio.home", qos: .userInitiated)
    private var refreshGeneration = 0

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThemeManager.shared.backgroundColor
        setupLayout()
        setupObservers()
        refreshSubtitles()
        if !PhotoLibraryService.shared.isLoading {
            PhotoLibraryService.shared.refresh { [weak self] in
                self?.refreshSubtitles()
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        refreshSubtitles()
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

        // En-tête de marque
        let mark = AppIconTileView(size: 46, image: PurioAssets.logo, symbol: "sparkles")
        let titleLabel = UIFactory.titleLabel("Purio")
        let subtitleLabel = UIFactory.subtitleLabel(L("Nettoyez vos photos, gardez l'essentiel."))
        let titleStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        titleStack.axis = .vertical
        titleStack.spacing = 1
        let headerRow = UIStackView(arrangedSubviews: [mark, titleStack])
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 12
        contentStack.addArrangedSubview(headerRow)
        contentStack.setCustomSpacing(18, after: headerRow)

        // Carte « Aujourd'hui, avant »
        dailyCard.addAction(UIAction { [weak self] _ in self?.openDailyTriage() }, for: .touchUpInside)
        contentStack.addArrangedSubview(dailyCard)
        contentStack.setCustomSpacing(14, after: dailyCard)

        // Carte photothèque
        contentStack.addArrangedSubview(makeStorageCard())
        contentStack.setCustomSpacing(14, after: contentStack.arrangedSubviews.last!)

        // Bannière accès limité
        let limited = LimitedAccessCard()
        limited.addAction(UIAction { [weak self] _ in self?.openSystemSettings() }, for: .touchUpInside)
        limitedCard = limited
        contentStack.addArrangedSubview(limited)

        // Outils
        let toolsTitle = UIFactory.sectionLabel(L("Nettoyer"))
        contentStack.setCustomSpacing(22, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(toolsTitle)
        contentStack.setCustomSpacing(12, after: toolsTitle)

        let tools = Tool.allCases
        let rowsStack = UIStackView()
        rowsStack.axis = .vertical
        rowsStack.spacing = 12
        var index = 0
        while index < tools.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 12
            row.distribution = .fillEqually
            row.alignment = .fill
            for offset in 0..<2 {
                if index + offset < tools.count {
                    let tool = tools[index + offset]
                    let card = ToolCardView(symbol: tool.symbol, title: tool.title)
                    card.addAction(UIAction { [weak self] _ in self?.openTool(tool) }, for: .touchUpInside)
                    card.onSwipe = { [weak self] in self?.swipeTool(tool) }
                    toolCards[tool] = card
                    row.addArrangedSubview(card)
                }
            }
            rowsStack.addArrangedSubview(row)
            index += 2
        }
        contentStack.addArrangedSubview(rowsStack)
        contentStack.setCustomSpacing(20, after: rowsStack)

        let footer = UIFactory.captionLabel(L("Tout se passe sur votre iPhone. Aucune photo n'est envoyée."))
        footer.textAlignment = .center
        contentStack.addArrangedSubview(footer)
    }

    private func makeStorageCard() -> UIView {
        let card = CardView(radius: 24)
        let badge = IconBadgeView(symbol: "internaldrive.fill", tint: ThemeManager.shared.accentColor, size: 50)
        storageBadge = badge

        sizeLabel.translatesAutoresizingMaskIntoConstraints = false
        sizeLabel.font = ThemeManager.roundedScaledFont(size: 30, weight: .bold, textStyle: .title1)
        sizeLabel.adjustsFontForContentSizeCategory = true
        sizeLabel.textColor = .label
        sizeLabel.text = "—"
        sizeLabel.adjustsFontSizeToFitWidth = true
        sizeLabel.minimumScaleFactor = 0.6

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = .preferredFont(forTextStyle: .footnote)
        countLabel.adjustsFontForContentSizeCategory = true
        countLabel.textColor = .secondaryLabel
        countLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [sizeLabel, countLabel])
        textStack.axis = .vertical
        textStack.spacing = 1

        let topRow = UIStackView(arrangedSubviews: [badge, textStack])
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 14

        let photoPill = PillTagView(symbol: "photo.fill", text: "—")
        photosPill = photoPill
        let videoPill = PillTagView(symbol: "video.fill", text: "—")
        videosPill = videoPill
        let pillsRow = UIStackView(arrangedSubviews: [photoPill, videoPill])
        pillsRow.translatesAutoresizingMaskIntoConstraints = false
        pillsRow.axis = .horizontal
        pillsRow.spacing = 8
        pillsRow.alignment = .center

        card.addSubview(topRow)
        card.addSubview(pillsRow)
        NSLayoutConstraint.activate([
            topRow.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            topRow.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            topRow.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),

            pillsRow.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 14),
            pillsRow.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            pillsRow.trailingAnchor.constraint(lessThanOrEqualTo: card.trailingAnchor, constant: -16),
            pillsRow.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16)
        ])
        return card
    }

    // MARK: - Notifications

    private func setupObservers() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleLibraryChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleStoreChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleSettingsChange), name: .didUpdateAppSettings, object: nil)
        center.addObserver(self, selector: #selector(handleStoreChange), name: .dailyTriageDidChange, object: nil)
    }

    @objc private func handleLibraryChange() {
        similarCache = nil
        blurryCache = nil
        latestDuplicateGroups = []
        refreshSubtitles()
    }

    @objc private func handleStoreChange() {
        updateToolSubtitles()
        updateDailyCard()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }

    func applyTheme() {
        glowView.applyTheme()
        storageBadge?.setTint(ThemeManager.shared.accentColor)
        limitedCard?.applyTheme()
        toolCards.values.forEach { $0.applyTheme() }
        dailyCard.applyTheme()
        updateDailyCard()
    }

    // MARK: - Résumés

    private func updateDailyCard() {
        let done = AppSettings.shared.hasTriagedToday
        let items = DailyReminderManager.todayItems()
        dailyCard.configure(done: done, count: items.count, dateText: DailyReminderManager.todayDateText())
    }

    private func refreshSubtitles() {
        let service = PhotoLibraryService.shared
        limitedCard?.isHidden = service.hasFullAccess || !AppSettings.shared.hasCompletedOnboarding

        guard service.isLoaded else {
            sizeLabel.text = "—"
            countLabel.text = L("Chargement de la photothèque…")
            photosPill?.setText("—")
            videosPill?.setText("—")
            updateDailyCard()
            return
        }

        let items = service.items
        let photosCount = items.filter { !$0.isVideo }.count
        let videosCount = items.count - photosCount
        let totalBytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
        sizeLabel.text = items.isEmpty ? "—" : ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        countLabel.text = items.isEmpty
            ? L("Aucune photo ni vidéo")
            : "\(LCount("%d photo", "%d photos", photosCount)) · \(LCount("%d vidéo", "%d vidéos", videosCount))"
        photosPill?.setText(LCount("%d photo", "%d photos", photosCount))
        videosPill?.setText(LCount("%d vidéo", "%d vidéos", videosCount))

        let visible = items.filter { !LibraryStore.shared.isExcluded($0.id) }
        refreshGeneration += 1
        let generation = refreshGeneration
        analysisQueue.async { [weak self] in
            let groups = PhotoAnalyzer.duplicates(in: visible)
            DispatchQueue.main.async {
                guard let self = self, self.refreshGeneration == generation else { return }
                self.latestDuplicateGroups = groups
                self.updateToolSubtitles()
            }
        }
        updateToolSubtitles()
        updateDailyCard()
    }

    private func updateToolSubtitles() {
        let store = LibraryStore.shared
        let visible = PhotoLibraryService.shared.items.filter { !store.isExcluded($0.id) }

        func summary(_ items: [MediaItem]) -> String {
            let bytes = items.reduce(Int64(0)) { $0 + $1.fileSize }
            return "\(LCount("%d élément", "%d éléments", items.count)) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"
        }

        // Captures
        let screenshots = visible.filter { $0.isScreenshot }
        toolCards[.screenshots]?.setSubtitle(screenshots.isEmpty ? L("Aucune capture d'écran") : summary(screenshots))

        // Live
        let lives = visible.filter { $0.isLivePhoto }
        toolCards[.live]?.setSubtitle(lives.isEmpty ? L("Aucune Live Photo") : summary(lives))

        // Vidéos
        let videos = visible.filter { $0.isVideo }.sorted { $0.fileSize > $1.fileSize }
        toolCards[.videos]?.setSubtitle(videos.isEmpty ? L("Aucune vidéo") : summary(videos))

        // Doublons
        let duplicateGroups = filterGroups(latestDuplicateGroups)
        if duplicateGroups.isEmpty {
            toolCards[.duplicates]?.setSubtitle(L("Aucun doublon"))
        } else {
            let bytes = duplicateGroups.reduce(Int64(0)) { $0 + $1.items.reduce(Int64(0)) { $0 + $1.fileSize } }
            toolCards[.duplicates]?.setSubtitle("\(LCount("%d groupe", "%d groupes", duplicateGroups.count)) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))")
        }

        // Similaires
        if let cache = similarCache {
            let groups = filterGroups(cache)
            if groups.isEmpty {
                toolCards[.similar]?.setSubtitle(L("Aucune photo similaire"))
            } else {
                let bytes = groups.reduce(Int64(0)) { $0 + $1.items.reduce(Int64(0)) { $0 + $1.fileSize } }
                toolCards[.similar]?.setSubtitle("\(LCount("%d groupe", "%d groupes", groups.count)) · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))")
            }
        } else {
            toolCards[.similar]?.setSubtitle(L("Touchez pour analyser"))
        }

        // Floues
        if let cache = blurryCache {
            let items = cache.filter { !store.isExcluded($0.id) }
            toolCards[.blurry]?.setSubtitle(items.isEmpty ? L("Aucune photo floue") : summary(items))
        } else {
            toolCards[.blurry]?.setSubtitle(L("Touchez pour analyser"))
        }
    }

    private func filterGroups(_ groups: [PhotoAnalyzer.Group]) -> [PhotoAnalyzer.Group] {
        let store = LibraryStore.shared
        return groups.compactMap { group in
            let items = group.items.filter { !store.isExcluded($0.id) }
            guard items.count > 1 else { return nil }
            let ids = Set(items.map { $0.id })
            return PhotoAnalyzer.Group(items: items, preselectedIDs: group.preselectedIDs.intersection(ids))
        }
    }

    // MARK: - Tri du jour

    private func openDailyTriage() {
        ThemeManager.shared.selectionHaptic()
        guard presentedViewController == nil else { return }
        let controller = DailyTriageViewController()
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    // MARK: - Outils

    private func toolItems(_ tool: Tool, groups: [PhotoAnalyzer.Group]) -> [MediaItem] {
        switch tool {
        case .screenshots:
            return PhotoLibraryService.shared.items.filter { !LibraryStore.shared.isExcluded($0.id) && $0.isScreenshot }
        case .live:
            return PhotoLibraryService.shared.items.filter { !LibraryStore.shared.isExcluded($0.id) && $0.isLivePhoto }
        case .videos:
            return PhotoLibraryService.shared.items.filter { !LibraryStore.shared.isExcluded($0.id) && $0.isVideo }
                .sorted { $0.fileSize > $1.fileSize }
        case .duplicates, .similar, .blurry:
            return groups.flatMap { $0.items }
        }
    }

    private func openTool(_ tool: Tool) {
        ThemeManager.shared.selectionHaptic()
        let store = LibraryStore.shared
        let visible = PhotoLibraryService.shared.items.filter { !store.isExcluded($0.id) }

        switch tool {
        case .screenshots:
            let items = visible.filter { $0.isScreenshot }
            pushReview(tool: tool, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
        case .live:
            let items = visible.filter { $0.isLivePhoto }
            pushReview(tool: tool, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
        case .videos:
            let items = visible.filter { $0.isVideo }.sorted { $0.fileSize > $1.fileSize }
            pushReview(tool: tool, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
        case .duplicates:
            analysisQueue.async { [weak self] in
                let groups = PhotoAnalyzer.duplicates(in: visible)
                DispatchQueue.main.async {
                    self?.pushReview(tool: tool, groups: groups)
                }
            }
        case .similar:
            if let cache = similarCache {
                pushReview(tool: tool, groups: filterGroups(cache))
            } else {
                runSimilarAnalysis(destination: .review)
            }
        case .blurry:
            if let cache = blurryCache {
                let items = cache.filter { !store.isExcluded($0.id) }
                pushReview(tool: tool, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
            } else {
                runBlurryAnalysis(destination: .review)
            }
        }
    }

    /// Lance le balayage façon Tinder directement sur la liste d'un outil.
    private func swipeTool(_ tool: Tool) {
        ThemeManager.shared.selectionHaptic()
        let store = LibraryStore.shared
        let visible = PhotoLibraryService.shared.items.filter { !store.isExcluded($0.id) }

        switch tool {
        case .screenshots, .live, .videos:
            let items = toolItems(tool, groups: [])
            presentSwipe(items: items, title: tool.title, tool: tool)
        case .duplicates:
            analysisQueue.async { [weak self] in
                let groups = PhotoAnalyzer.duplicates(in: visible)
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    let filtered = self.filterGroups(groups)
                    let items = filtered.flatMap { $0.items }
                    self.presentSwipe(items: items, title: tool.title, tool: tool)
                }
            }
        case .similar:
            if let cache = similarCache {
                let items = filterGroups(cache).flatMap { $0.items }
                presentSwipe(items: items, title: tool.title, tool: tool)
            } else {
                runSimilarAnalysis(destination: .swipe)
            }
        case .blurry:
            if let cache = blurryCache {
                let items = cache.filter { !store.isExcluded($0.id) }
                presentSwipe(items: items, title: tool.title, tool: tool)
            } else {
                runBlurryAnalysis(destination: .swipe)
            }
        }
    }

    private func presentSwipe(items: [MediaItem], title: String, tool: Tool?) {
        guard !items.isEmpty else {
            if let tool = tool {
                let message: String
                switch tool {
                case .duplicates: message = L("Aucun doublon")
                case .similar: message = L("Aucune photo similaire")
                case .blurry: message = L("Aucune photo floue")
                case .screenshots: message = L("Aucune capture d'écran")
                case .live: message = L("Aucune Live Photo")
                case .videos: message = L("Aucune vidéo")
                }
                Toast.show(message, in: view)
            } else {
                Toast.show(L("Aucun élément ne correspond dans votre photothèque."), in: view)
            }
            return
        }
        guard presentedViewController == nil else { return }
        let controller = SwipeViewController(items: items, mode: .normal, sessionTitle: title)
        controller.modalPresentationStyle = .fullScreen
        present(controller, animated: true)
    }

    private func pushReview(tool: Tool, groups: [PhotoAnalyzer.Group]) {
        let vc = ReviewGridViewController(title: tool.title,
                                          symbol: tool.symbol,
                                          groups: groups,
                                          showsGroupHeaders: tool == .duplicates || tool == .similar)
        navigationController?.pushViewController(vc, animated: true)
    }

    private func runSimilarAnalysis(destination: AnalysisDestination) {
        let token = CancelToken()
        let visible = PhotoLibraryService.shared.items.filter { !LibraryStore.shared.isExcluded($0.id) }
        let overlay = ProgressOverlay.show(in: view,
                                           title: L("Analyse des photos similaires"),
                                           detail: L("Les photos restent sur votre iPhone."),
                                           cancellable: true) {
            token.cancel()
        }
        analysisQueue.async { [weak self] in
            let groups = PhotoAnalyzer.similar(in: visible,
                                               progress: { value in DispatchQueue.main.async { overlay.setProgress(value) } },
                                               isCancelled: { token.isCancelled })
            DispatchQueue.main.async {
                overlay.dismiss()
                guard let self = self, !token.isCancelled else { return }
                self.similarCache = groups
                let filtered = self.filterGroups(groups)
                self.updateToolSubtitles()
                switch destination {
                case .review:
                    self.pushReview(tool: .similar, groups: filtered)
                case .swipe:
                    self.presentSwipe(items: filtered.flatMap { $0.items }, title: Tool.similar.title, tool: .similar)
                }
            }
        }
    }

    private func runBlurryAnalysis(destination: AnalysisDestination) {
        let token = CancelToken()
        let visible = PhotoLibraryService.shared.items.filter { !LibraryStore.shared.isExcluded($0.id) }
        let overlay = ProgressOverlay.show(in: view,
                                           title: L("Analyse des photos floues"),
                                           detail: L("Les photos restent sur votre iPhone."),
                                           cancellable: true) {
            token.cancel()
        }
        analysisQueue.async { [weak self] in
            let items = PhotoAnalyzer.blurry(in: visible,
                                             progress: { value in DispatchQueue.main.async { overlay.setProgress(value) } },
                                             isCancelled: { token.isCancelled })
            DispatchQueue.main.async {
                overlay.dismiss()
                guard let self = self, !token.isCancelled else { return }
                self.blurryCache = items
                self.updateToolSubtitles()
                switch destination {
                case .review:
                    self.pushReview(tool: .blurry, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
                case .swipe:
                    self.presentSwipe(items: items, title: Tool.blurry.title, tool: .blurry)
                }
            }
        }
    }

    private func openSystemSettings() {
        ThemeManager.shared.selectionHaptic()
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Carte « Aujourd'hui, avant »

private final class DailyHeroCard: UIControl {

    private let gradientCard = GradientCardView(radius: 24)
    private let badge = IconBadgeView(symbol: "calendar.badge.clock", tint: .white, background: UIColor.white.withAlphaComponent(0.22), size: 46)
    private let eyebrowLabel = UILabel()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let chevron = UIImageView()

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        gradientCard.isUserInteractionEnabled = false
        addSubview(gradientCard)
        NSLayoutConstraint.activate([
            gradientCard.topAnchor.constraint(equalTo: topAnchor),
            gradientCard.bottomAnchor.constraint(equalTo: bottomAnchor),
            gradientCard.leadingAnchor.constraint(equalTo: leadingAnchor),
            gradientCard.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        eyebrowLabel.translatesAutoresizingMaskIntoConstraints = false
        eyebrowLabel.font = ThemeManager.roundedScaledFont(size: 12, weight: .bold, textStyle: .caption1)
        eyebrowLabel.adjustsFontForContentSizeCategory = true
        eyebrowLabel.textColor = UIColor.white.withAlphaComponent(0.86)
        eyebrowLabel.text = L("Tri du jour")
        eyebrowLabel.numberOfLines = 0

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 21, weight: .bold, textStyle: .title3)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .white
        titleLabel.text = L("Aujourd'hui, avant")
        titleLabel.numberOfLines = 0

        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = UIColor.white.withAlphaComponent(0.90)
        detailLabel.numberOfLines = 0

        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.image = UIImage(systemName: "chevron.right",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold))
        chevron.tintColor = UIColor.white.withAlphaComponent(0.9)
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        let textStack = UIStackView(arrangedSubviews: [eyebrowLabel, titleLabel, detailLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2

        let row = UIStackView(arrangedSubviews: [badge, textStack, chevron])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isUserInteractionEnabled = false
        gradientCard.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: gradientCard.topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: gradientCard.bottomAnchor, constant: -16),
            row.leadingAnchor.constraint(equalTo: gradientCard.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: gradientCard.trailingAnchor, constant: -16)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        configure(done: AppSettings.shared.hasTriagedToday, count: DailyReminderManager.todayItems().count,
                  dateText: DailyReminderManager.todayDateText())
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(done: Bool, count: Int, dateText: String) {
        if done {
            titleLabel.text = L("C'est fait pour aujourd'hui")
            detailLabel.text = L("Revenez demain pour les souvenirs d'un autre jour.")
            eyebrowLabel.text = L("Tri du jour")
        } else if count == 0 {
            titleLabel.text = L("Aujourd'hui, avant")
            detailLabel.text = LF("Aucune photo du %@, les années précédentes.", dateText)
            eyebrowLabel.text = L("Tri du jour")
        } else {
            titleLabel.text = L("Aujourd'hui, avant")
            detailLabel.text = count == 1
                ? LF("%d photo du %@, les années précédentes", 1, dateText)
                : LF("%d photos du %@, les années précédentes", count, dateText)
            eyebrowLabel.text = L("Tri du jour")
        }
        accessibilityLabel = "\(eyebrowLabel.text ?? "") : \(titleLabel.text ?? ""). \(detailLabel.text ?? "")"
    }

    func applyTheme() {
        gradientCard.applyTheme()
    }

    override var isHighlighted: Bool {
        didSet {
            guard ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.975, y: 0.975) : .identity
            }
        }
    }
}

// MARK: - Carte outil (grille)

private final class ToolCardView: UIControl {

    var onSwipe: (() -> Void)?
    private let badge: IconBadgeView
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let chevron = UIImageView()
    private let swipeButton = SwipePillButton(frame: .zero)

    init(symbol: String, title: String) {
        badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 42)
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

        titleLabel.font = ThemeManager.roundedScaledFont(size: 15.5, weight: .semibold, textStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.numberOfLines = 0
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        titleLabel.setContentHuggingPriority(.required, for: .vertical)

        subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.text = L("Chargement…")
        subtitleLabel.numberOfLines = 0

        chevron.image = UIImage(systemName: "chevron.right",
                                withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)
        chevron.translatesAutoresizingMaskIntoConstraints = false

        let topRow = UIStackView(arrangedSubviews: [badge, chevron])
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.distribution = .equalSpacing
        topRow.isUserInteractionEnabled = false

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.isUserInteractionEnabled = false

        swipeButton.addAction(UIAction { [weak self] _ in self?.onSwipe?() }, for: .touchUpInside)
        swipeButton.accessibilityLabel = "\(L("Balayer cette liste")) : \(title)"

        addSubview(topRow)
        addSubview(textStack)
        addSubview(swipeButton)

        NSLayoutConstraint.activate([
            topRow.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            topRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            topRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),

            textStack.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 10),
            textStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            textStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),

            swipeButton.topAnchor.constraint(equalTo: textStack.bottomAnchor, constant: 10),
            swipeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            swipeButton.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            swipeButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            swipeButton.heightAnchor.constraint(equalToConstant: 32)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setSubtitle(_ text: String) {
        subtitleLabel.text = text
        accessibilityValue = text
    }

    func applyTheme() {
        badge.setTint(ThemeManager.shared.accentColor)
        swipeButton.applyTheme()
        layer.shadowColor = ThemeManager.shared.shadowColor.resolvedColor(with: traitCollection).cgColor
    }

    override var isHighlighted: Bool {
        didSet {
            guard ThemeManager.shared.animationsEnabled else { return }
            UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.97, y: 0.97)
                    : .identity
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = ThemeManager.shared.shadowColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }
}

// MARK: - Petit bouton « Balayer »

final class SwipePillButton: UIButton {

    private let captionLabel = UILabel()
    private let iconView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.image = UIImage(systemName: "hand.draw.fill",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))
        iconView.contentMode = .center
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = ThemeManager.roundedScaledFont(size: 12.5, weight: .bold, textStyle: .caption1)
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.text = L("Balayer")
        captionLabel.numberOfLines = 1
        captionLabel.adjustsFontSizeToFitWidth = true
        captionLabel.minimumScaleFactor = 0.8

        let stack = UIStackView(arrangedSubviews: [iconView, captionLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 5
        stack.isUserInteractionEnabled = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        ])
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func applyTheme() {
        backgroundColor = ThemeManager.shared.softAccentColor
        captionLabel.textColor = ThemeManager.shared.accentColor
        iconView.tintColor = ThemeManager.shared.accentColor
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.65 : 1.0 }
    }
}

// MARK: - Bannière accès limité

private final class LimitedAccessCard: UIControl {

    private let badge = IconBadgeView(symbol: "exclamationmark.triangle.fill", tint: .white, background: UIColor.systemOrange, size: 38)

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.8
        layer.borderColor = UIColor.systemOrange.withAlphaComponent(0.45).cgColor

        let title = UILabel()
        title.font = ThemeManager.roundedScaledFont(size: 15, weight: .semibold, textStyle: .subheadline)
        title.textColor = .label
        title.text = L("Accès limité aux photos")
        title.numberOfLines = 0

        let detail = UILabel()
        detail.font = .preferredFont(forTextStyle: .footnote)
        detail.textColor = .secondaryLabel
        detail.text = L("Autorisez toutes les photos pour un nettoyage complet.")
        detail.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [title, detail])
        textStack.axis = .vertical
        textStack.spacing = 1

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right",
                                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [badge, textStack, chevron])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isUserInteractionEnabled = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title.text
        accessibilityHint = detail.text
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func applyTheme() {
        badge.setTint(.white, background: .systemOrange)
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.85 : 1.0 }
    }
}
