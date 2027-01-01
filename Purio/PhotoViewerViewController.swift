//
//  PhotoViewerViewController.swift
//  Purio
//
//  Visionneuse plein écran : photo ou vidéo en grand, zoom par pincement et
//  double-tap, balayage entre les éléments, lecture des vidéos, infos et
//  sélection directe (pastille) sans quitter la visionneuse.
//

import UIKit
import Photos
import AVFoundation

final class PhotoViewerViewController: UIViewController, UIScrollViewDelegate {

    private let items: [MediaItem]
    private var index: Int
    private var selectedIDs: Set<String>
    private let screenTitle: String?
    private let onSelectionChange: ((Set<String>) -> Void)?

    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .large)
    private let topBar = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let bottomBar = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let closeButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private let counterLabel = UILabel()
    private let titleLabel = UILabel()
    private let infoLabel = UILabel()
    private let prevButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)
    private let selectButton = UIButton(type: .system)
    private let playButton = UIButton(type: .system)

    private var requestID: PHImageRequestID?
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var endObserver: NSObjectProtocol?
    private var isLoadingPlayer = false

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    // MARK: - Init

    init(items: [MediaItem], startIndex: Int, selectedIDs: Set<String>, title: String?, onSelectionChange: ((Set<String>) -> Void)? = nil) {
        self.items = items
        self.index = min(max(startIndex, 0), max(items.count - 1, 0))
        self.selectedIDs = selectedIDs
        self.screenTitle = title
        self.onSelectionChange = onSelectionChange
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let observer = endObserver { NotificationCenter.default.removeObserver(observer) }
        if let requestID = requestID { PhotoLibraryService.shared.cancelImageRequest(requestID) }
        player?.pause()
    }

    private var currentItem: MediaItem {
        items[min(max(index, 0), max(items.count - 1, 0))]
    }

    // MARK: - Cycle de vie

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 6
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.backgroundColor = .clear
        view.addSubview(scrollView)

        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        scrollView.addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipe(_:)))
        swipeLeft.direction = .left
        view.addGestureRecognizer(swipeLeft)
        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipe(_:)))
        swipeRight.direction = .right
        view.addGestureRecognizer(swipeRight)

        spinner.color = .white
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        // Barre du haut
        topBar.isUserInteractionEnabled = true
        view.addSubview(topBar)

        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        closeButton.layer.cornerRadius = 20
        closeButton.layer.cornerCurve = .continuous
        closeButton.tintColor = .white
        closeButton.setImage(UIImage(systemName: "xmark",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)),
                             for: .normal)
        UIFactory.centerIcon(in: closeButton)
        closeButton.accessibilityLabel = L("Fermer")
        closeButton.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        topBar.contentView.addSubview(closeButton)

        shareButton.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        shareButton.layer.cornerRadius = 20
        shareButton.layer.cornerCurve = .continuous
        shareButton.tintColor = .white
        shareButton.setImage(UIImage(systemName: "square.and.arrow.up",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)),
                             for: .normal)
        UIFactory.centerIcon(in: shareButton)
        shareButton.accessibilityLabel = L("Partager")
        shareButton.addAction(UIAction { [weak self] _ in self?.shareTapped() }, for: .touchUpInside)
        topBar.contentView.addSubview(shareButton)

        counterLabel.font = ThemeManager.roundedFont(size: 15, weight: .semibold)
        counterLabel.textColor = .white
        counterLabel.textAlignment = .center
        topBar.contentView.addSubview(counterLabel)

        titleLabel.font = .preferredFont(forTextStyle: .caption1)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.72)
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.75
        topBar.contentView.addSubview(titleLabel)

        // Barre du bas
        bottomBar.isUserInteractionEnabled = true
        view.addSubview(bottomBar)

        infoLabel.font = .preferredFont(forTextStyle: .footnote)
        infoLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        infoLabel.textAlignment = .center
        infoLabel.numberOfLines = 2
        bottomBar.contentView.addSubview(infoLabel)

        for (button, symbol, label) in [(prevButton, "chevron.left", L("Photo précédente")),
                                        (nextButton, "chevron.right", L("Photo suivante"))] {
            button.backgroundColor = UIColor.white.withAlphaComponent(0.16)
            button.layer.cornerRadius = 22
            button.layer.cornerCurve = .continuous
            button.tintColor = .white
            button.setImage(UIImage(systemName: symbol,
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)),
                            for: .normal)
            UIFactory.centerIcon(in: button)
            button.accessibilityLabel = label
            bottomBar.contentView.addSubview(button)
        }
        prevButton.addAction(UIAction { [weak self] _ in self?.go(-1) }, for: .touchUpInside)
        nextButton.addAction(UIAction { [weak self] _ in self?.go(1) }, for: .touchUpInside)

        selectButton.addAction(UIAction { [weak self] _ in self?.toggleSelection() }, for: .touchUpInside)
        bottomBar.contentView.addSubview(selectButton)

        // Bouton lecture (vidéos)
        playButton.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        playButton.layer.cornerRadius = 36
        playButton.layer.borderWidth = 1.6
        playButton.layer.borderColor = UIColor.white.withAlphaComponent(0.8).cgColor
        playButton.tintColor = .white
        playButton.layer.shadowColor = UIColor.black.cgColor
        playButton.layer.shadowOpacity = 0.35
        playButton.layer.shadowRadius = 12
        playButton.layer.shadowOffset = CGSize(width: 0, height: 5)
        playButton.setImage(UIImage(systemName: "play.fill",
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .bold)),
                            for: .normal)
        UIFactory.centerIcon(in: playButton)
        playButton.accessibilityLabel = L("Lire la vidéo")
        playButton.addAction(UIAction { [weak self] _ in self?.togglePlayback() }, for: .touchUpInside)
        view.addSubview(playButton)

        loadCurrentItem()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPlayback()
    }

    // MARK: - Disposition

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width
        let h = view.bounds.height
        let top = view.safeAreaInsets.top
        let bottom = view.safeAreaInsets.bottom

        scrollView.frame = view.bounds
        if scrollView.zoomScale <= 1.01 {
            imageView.frame = scrollView.bounds
        }
        spinner.center = CGPoint(x: w / 2, y: h / 2)
        playerLayer?.frame = view.bounds

        let controlsY = h - bottom - 50
        let infoY = controlsY - 44
        let barY = infoY - 10
        topBar.frame = CGRect(x: 0, y: 0, width: w, height: top + 54)
        bottomBar.frame = CGRect(x: 0, y: barY, width: w, height: h - barY)

        closeButton.frame = CGRect(x: 16, y: top + 6, width: 40, height: 40)
        shareButton.frame = CGRect(x: w - 56, y: top + 6, width: 40, height: 40)
        counterLabel.frame = CGRect(x: 68, y: top + 8, width: w - 136, height: 20)
        titleLabel.frame = CGRect(x: 68, y: top + 28, width: w - 136, height: 16)
        infoLabel.frame = CGRect(x: 16, y: infoY, width: w - 32, height: 40)

        prevButton.frame = CGRect(x: 20, y: controlsY, width: 44, height: 44)
        nextButton.frame = CGRect(x: w - 64, y: controlsY, width: 44, height: 44)
        let selectWidth = min(210, w - 148)
        selectButton.frame = CGRect(x: (w - selectWidth) / 2, y: controlsY, width: selectWidth, height: 44)

        playButton.frame = CGRect(x: (w - 72) / 2, y: (h - 72) / 2 - 12, width: 72, height: 72)
        playButton.layer.cornerRadius = 36
    }

    // MARK: - Contenu

    private func loadCurrentItem() {
        guard !items.isEmpty else { return }
        stopPlayback()
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
            self.requestID = nil
        }
        scrollView.setZoomScale(1, animated: false)
        imageView.frame = scrollView.bounds
        imageView.image = nil
        spinner.startAnimating()

        let item = currentItem
        counterLabel.text = "\(index + 1) / \(items.count)"
        titleLabel.text = screenTitle
        var parts: [String] = []
        if let kind = item.kindTitle { parts.append(kind) }
        parts.append(item.detailText)
        infoLabel.text = parts.joined(separator: " · ")

        let canPrev = index > 0
        let canNext = index < items.count - 1
        prevButton.isEnabled = canPrev
        prevButton.alpha = canPrev ? 1 : 0.32
        nextButton.isEnabled = canNext
        nextButton.alpha = canNext ? 1 : 0.32
        playButton.isHidden = !item.isVideo
        refreshSelectButton()

        let maxDim = max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) * UIScreen.main.scale
        requestID = PhotoLibraryService.shared.requestFullImage(for: item.id,
                                                               targetSize: CGSize(width: maxDim, height: maxDim)) { [weak self] image in
            guard let self = self, self.currentItem.id == item.id else { return }
            self.spinner.stopAnimating()
            self.imageView.image = image
        }
    }

    private func refreshSelectButton() {
        guard !items.isEmpty else { return }
        let selected = selectedIDs.contains(currentItem.id)
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.imagePadding = 7
        config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        config.image = UIImage(systemName: selected ? "checkmark.circle.fill" : "circle")
        let titleText = selected ? L("Sélectionné") : L("Sélectionner")
        var attributed = AttributedString(titleText)
        attributed.font = ThemeManager.roundedFont(size: 14, weight: .semibold)
        config.attributedTitle = attributed
        config.baseBackgroundColor = selected
            ? ThemeManager.shared.accentFillColor
            : UIColor.white.withAlphaComponent(0.16)
        config.baseForegroundColor = selected
            ? ThemeManager.shared.accentForegroundColor
            : .white
        selectButton.configuration = config
        selectButton.accessibilityLabel = titleText
        selectButton.accessibilityValue = selected ? L("Sélectionné") : nil
        selectButton.accessibilityTraits = selected ? [.button, .selected] : .button
    }

    // MARK: - Actions

    private func go(_ delta: Int) {
        guard scrollView.zoomScale <= 1.01 else { return }
        let newIndex = index + delta
        guard newIndex >= 0, newIndex < items.count else { return }
        index = newIndex
        ThemeManager.shared.selectionHaptic()
        if ThemeManager.shared.animationsEnabled {
            UIView.transition(with: view, duration: 0.2, options: [.transitionCrossDissolve, .allowAnimatedContent]) {
                self.loadCurrentItem()
            }
        } else {
            loadCurrentItem()
        }
    }

    private func toggleSelection() {
        guard !items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        let id = currentItem.id
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
        refreshSelectButton()
        onSelectionChange?(selectedIDs)
    }

    @objc private func handleSwipe(_ gesture: UISwipeGestureRecognizer) {
        guard scrollView.zoomScale <= 1.01 else { return }
        go(gesture.direction == .left ? 1 : -1)
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if scrollView.zoomScale > 1.01 {
            scrollView.setZoomScale(1, animated: true)
            return
        }
        let point = gesture.location(in: imageView)
        let target: CGFloat = 2.5
        let w = scrollView.bounds.width / target
        let h = scrollView.bounds.height / target
        let rect = CGRect(x: point.x - w / 2, y: point.y - h / 2, width: w, height: h)
        scrollView.zoom(to: rect, animated: true)
    }

    // MARK: - Zoom

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        let w = scrollView.bounds.width
        let h = scrollView.bounds.height
        var frame = imageView.frame
        frame.origin.x = frame.width < w ? (w - frame.width) / 2 : 0
        frame.origin.y = frame.height < h ? (h - frame.height) / 2 : 0
        imageView.frame = frame
    }

    // MARK: - Partage

    @objc private func shareTapped() {
        guard !items.isEmpty else { return }
        ThemeManager.shared.selectionHaptic()
        if let image = imageView.image {
            presentShareSheet(items: [image])
            return
        }
        // Image pas encore chargée : on la demande, puis on ouvre la feuille de partage.
        let item = currentItem
        let maxDim = max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) * UIScreen.main.scale
        _ = PhotoLibraryService.shared.requestFullImage(for: item.id,
                                                        targetSize: CGSize(width: maxDim, height: maxDim)) { [weak self] image in
            guard let self = self, let image = image else { return }
            DispatchQueue.main.async {
                self.presentShareSheet(items: [image])
            }
        }
    }

    private func presentShareSheet(items: [Any]) {
        guard presentedViewController == nil else { return }
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = shareButton
            popover.sourceRect = shareButton.bounds
        }
        present(activity, animated: true)
    }

    // MARK: - Lecture vidéo

    private func togglePlayback() {
        guard !items.isEmpty else { return }
        let item = currentItem
        guard item.isVideo else { return }
        if let player = player {
            if player.timeControlStatus == .playing {
                player.pause()
                setPlayIcon(playing: false)
            } else {
                player.play()
                setPlayIcon(playing: true)
            }
            return
        }
        guard !isLoadingPlayer, let asset = PhotoLibraryService.shared.asset(for: item.id) else { return }
        isLoadingPlayer = true
        spinner.startAnimating()
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic
        PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { [weak self] playerItem, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoadingPlayer = false
                self.spinner.stopAnimating()
                guard let playerItem = playerItem, self.currentItem.id == item.id else { return }
                let player = AVPlayer(playerItem: playerItem)
                let layer = AVPlayerLayer(player: player)
                layer.videoGravity = .resizeAspect
                layer.frame = self.view.bounds
                self.view.layer.insertSublayer(layer, above: self.scrollView.layer)
                self.player = player
                self.playerLayer = layer
                self.endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
                                                                          object: playerItem, queue: .main) { [weak self] _ in
                    self?.stopPlayback()
                }
                player.play()
                self.setPlayIcon(playing: true)
            }
        }
    }

    private func setPlayIcon(playing: Bool) {
        let symbol = playing ? "pause.fill" : "play.fill"
        playButton.setImage(UIImage(systemName: symbol,
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .bold)),
                            for: .normal)
        playButton.accessibilityLabel = playing ? L("Pause") : L("Lire la vidéo")
    }

    private func stopPlayback() {
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
            endObserver = nil
        }
        player?.pause()
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        player = nil
        isLoadingPlayer = false
        setPlayIcon(playing: false)
    }
}
