//
//  HomeViewController.swift
//  Purio
//
//  Onglet « Nettoyer » : poids de la photothèque et outils de nettoyage
//  (doublons, similaires, captures, floues, Live, vidéos).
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

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let sizeLabel = UILabel()
    private let countLabel = UILabel()
    private var storageBadge: IconBadgeView?
    private var limitedCard: LimitedAccessCard?
    private var toolCards: [Tool: ToolCardView] = [:]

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
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInset.bottom = 92
        view.addSubview(scrollView)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 12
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

        // En-tête
        let headerStack = UIStackView(arrangedSubviews: [
            UIFactory.titleLabel("Purio"),
            UIFactory.subtitleLabel(L("Nettoyez vos photos, gardez l'essentiel."))
        ])
        headerStack.axis = .vertical
        headerStack.spacing = 2
        contentStack.addArrangedSubview(headerStack)
        contentStack.setCustomSpacing(16, after: headerStack)

        // Carte photothèque
        contentStack.addArrangedSubview(makeStorageCard())
        contentStack.setCustomSpacing(16, after: contentStack.arrangedSubviews.last!)

        // Bannière accès limité
        let limited = LimitedAccessCard()
        limited.addAction(UIAction { [weak self] _ in self?.openSystemSettings() }, for: .touchUpInside)
        limitedCard = limited
        contentStack.addArrangedSubview(limited)

        // Outils
        let toolsTitle = UIFactory.sectionLabel(L("Nettoyer"))
        contentStack.setCustomSpacing(18, after: contentStack.arrangedSubviews.last!)
        contentStack.addArrangedSubview(toolsTitle)
        contentStack.setCustomSpacing(8, after: toolsTitle)

        let toolsStack = UIStackView()
        toolsStack.axis = .vertical
        toolsStack.spacing = 10
        for tool in Tool.allCases {
            let card = ToolCardView(symbol: tool.symbol, title: tool.title)
            card.addAction(UIAction { [weak self] _ in self?.openTool(tool) }, for: .touchUpInside)
            toolCards[tool] = card
            toolsStack.addArrangedSubview(card)
        }
        contentStack.addArrangedSubview(toolsStack)
        contentStack.setCustomSpacing(16, after: toolsStack)

        let footer = UIFactory.captionLabel(L("Tout se passe sur votre iPhone. Aucune photo n'est envoyée."))
        footer.textAlignment = .center
        contentStack.addArrangedSubview(footer)
    }

    private func makeStorageCard() -> UIView {
        let card = CardView(radius: 20)
        let badge = IconBadgeView(symbol: "internaldrive.fill", tint: ThemeManager.shared.accentColor, size: 46)
        storageBadge = badge

        sizeLabel.translatesAutoresizingMaskIntoConstraints = false
        sizeLabel.font = ThemeManager.roundedFont(size: 28, weight: .bold)
        sizeLabel.textColor = .label
        sizeLabel.text = "—"
        sizeLabel.adjustsFontSizeToFitWidth = true
        sizeLabel.minimumScaleFactor = 0.7

        countLabel.translatesAutoresizingMaskIntoConstraints = false
        countLabel.font = .preferredFont(forTextStyle: .footnote)
        countLabel.textColor = .secondaryLabel

        let textStack = UIStackView(arrangedSubviews: [sizeLabel, countLabel])
        textStack.axis = .vertical
        textStack.spacing = 1

        let row = UIStackView(arrangedSubviews: [badge, textStack])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 14
        card.addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16)
        ])
        return card
    }

    // MARK: - Notifications

    private func setupObservers() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleLibraryChange), name: .libraryDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleStoreChange), name: .libraryStoreDidChange, object: nil)
        center.addObserver(self, selector: #selector(handleSettingsChange), name: .didUpdateAppSettings, object: nil)
    }

    @objc private func handleLibraryChange() {
        similarCache = nil
        blurryCache = nil
        latestDuplicateGroups = []
        refreshSubtitles()
    }

    @objc private func handleStoreChange() {
        updateToolSubtitles()
    }

    @objc private func handleSettingsChange() {
        applyTheme()
    }

    func applyTheme() {
        storageBadge?.setTint(ThemeManager.shared.accentColor)
        limitedCard?.applyTheme()
        toolCards.values.forEach { $0.applyTheme() }
    }

    // MARK: - Résumés

    private func refreshSubtitles() {
        let service = PhotoLibraryService.shared
        limitedCard?.isHidden = service.hasFullAccess || !AppSettings.shared.hasCompletedOnboarding

        guard service.isLoaded else {
            sizeLabel.text = "—"
            countLabel.text = L("Chargement de la photothèque…")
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

    // MARK: - Outils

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
                runSimilarAnalysis()
            }
        case .blurry:
            if let cache = blurryCache {
                let items = cache.filter { !store.isExcluded($0.id) }
                pushReview(tool: tool, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
            } else {
                runBlurryAnalysis()
            }
        }
    }

    private func pushReview(tool: Tool, groups: [PhotoAnalyzer.Group]) {
        let vc = ReviewGridViewController(title: tool.title,
                                          symbol: tool.symbol,
                                          groups: groups,
                                          showsGroupHeaders: tool == .duplicates || tool == .similar)
        navigationController?.pushViewController(vc, animated: true)
    }

    private func runSimilarAnalysis() {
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
                self.updateToolSubtitles()
                self.pushReview(tool: .similar, groups: groups)
            }
        }
    }

    private func runBlurryAnalysis() {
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
                self.pushReview(tool: .blurry, groups: [PhotoAnalyzer.Group(items: items, preselectedIDs: [])])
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

// MARK: - Carte outil

private final class ToolCardView: UIControl {

    private let badge: IconBadgeView
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    init(symbol: String, title: String) {
        badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 40)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.cardColor
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7

        titleLabel.font = ThemeManager.roundedFont(size: 16, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontForContentSizeCategory = true

        subtitleLabel.font = .preferredFont(forTextStyle: .footnote)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.text = L("Chargement…")
        subtitleLabel.numberOfLines = 2
        subtitleLabel.adjustsFontForContentSizeCategory = true

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 1

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right",
                                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [badge, textStack, chevron])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isUserInteractionEnabled = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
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
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted
                    ? CGAffineTransform(scaleX: 0.985, y: 0.985)
                    : .identity
                self.alpha = self.isHighlighted ? 0.9 : 1.0
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
    }
}

// MARK: - Bannière accès limité

private final class LimitedAccessCard: UIControl {

    private let badge = IconBadgeView(symbol: "exclamationmark.triangle.fill", tint: .systemOrange, size: 38)

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.cardColor
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7
        layer.borderColor = UIColor.systemOrange.withAlphaComponent(0.45).cgColor

        let title = UILabel()
        title.font = ThemeManager.roundedFont(size: 15, weight: .semibold)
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
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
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
        badge.setTint(.systemOrange)
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.85 : 1.0 }
    }
}
