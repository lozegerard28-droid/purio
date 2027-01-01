//
//  SwipeCardView.swift
//  Purio
//
//  Carte plein écran du balayage : photo ou vidéo (vignette), zoom par
//  pincement, date et poids, badge de type, tampons « GARDER » / « SUPPRIMER ».
//

import UIKit
import Photos
import AVFoundation

final class SwipeCardView: UIView, UIScrollViewDelegate {

    private let clipView = UIView()
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let gradientLayer = CAGradientLayer()
    private let dateLabel = UILabel()
    private let detailLabel = UILabel()
    private let kindPill = UIStackView()
    private let kindIcon = UIImageView()
    private let kindLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .large)
    private let keepStamp = InsetLabel()
    private let deleteStamp = InsetLabel()
    private let playButton = UIButton(type: .custom)

    private var requestID: PHImageRequestID?
    private var currentID: String?
    private var currentItem: MediaItem?
    /// Action VoiceOver : vrai pour garder, faux pour ajouter à la liste à supprimer.
    var onDecision: ((Bool) -> Void)?
    private var player: AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var endObserver: NSObjectProtocol?
    private var isLoadingPlayer = false

    var isZoomed: Bool { scrollView.zoomScale > 1.01 }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        layer.shadowOpacity = 1
        layer.shadowRadius = 22
        layer.shadowOffset = CGSize(width: 0, height: 12)
        layer.cornerRadius = 28
        layer.cornerCurve = .continuous
        backgroundColor = ThemeManager.shared.elevatedCardColor
        clipsToBounds = false

        clipView.layer.cornerRadius = 28
        clipView.layer.cornerCurve = .continuous
        clipView.clipsToBounds = true
        clipView.backgroundColor = ThemeManager.shared.cardColor
        addSubview(clipView)

        scrollView.delegate = self
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 4
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.backgroundColor = .clear
        clipView.addSubview(scrollView)

        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        scrollView.addSubview(imageView)

        gradientLayer.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.74).cgColor]
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        clipView.layer.addSublayer(gradientLayer)

        dateLabel.font = ThemeManager.roundedFont(size: 17, weight: .semibold)
        dateLabel.textColor = .white
        dateLabel.numberOfLines = 1
        dateLabel.adjustsFontSizeToFitWidth = true
        dateLabel.minimumScaleFactor = 0.7
        clipView.addSubview(dateLabel)

        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = UIColor.white.withAlphaComponent(0.88)
        detailLabel.numberOfLines = 1
        clipView.addSubview(detailLabel)

        kindPill.axis = .horizontal
        kindPill.spacing = 5
        kindPill.alignment = .center
        kindPill.isLayoutMarginsRelativeArrangement = true
        kindPill.layoutMargins = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 11)
        kindPill.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        kindPill.layer.cornerRadius = 15
        kindPill.layer.cornerCurve = .continuous
        kindPill.isUserInteractionEnabled = false
        kindIcon.tintColor = .white
        kindIcon.contentMode = .center
        kindLabel.font = ThemeManager.roundedFont(size: 12, weight: .semibold)
        kindLabel.textColor = .white
        kindPill.addArrangedSubview(kindIcon)
        kindPill.addArrangedSubview(kindLabel)
        clipView.addSubview(kindPill)

        spinner.color = .white
        spinner.hidesWhenStopped = true
        clipView.addSubview(spinner)

        configureStamp(keepStamp, text: L("GARDER"), color: .systemGreen, rotation: -0.2)
        configureStamp(deleteStamp, text: L("SUPPRIMER"), color: .systemRed, rotation: 0.2)
        keepStamp.alpha = 0
        deleteStamp.alpha = 0
        clipView.addSubview(keepStamp)
        clipView.addSubview(deleteStamp)

        // Bouton lecture (centré) pour les vidéos.
        playButton.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        playButton.layer.cornerRadius = 34
        playButton.layer.borderWidth = 1.6
        playButton.layer.borderColor = UIColor.white.withAlphaComponent(0.8).cgColor
        playButton.tintColor = .white
        playButton.layer.shadowColor = UIColor.black.cgColor
        playButton.layer.shadowOpacity = 0.35
        playButton.layer.shadowRadius = 12
        playButton.layer.shadowOffset = CGSize(width: 0, height: 5)
        playButton.imageView?.contentMode = .center
        playButton.contentHorizontalAlignment = .center
        playButton.contentVerticalAlignment = .center
        playButton.setImage(UIImage(systemName: "play.fill",
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 26, weight: .bold)),
                            for: .normal)
        playButton.accessibilityLabel = L("Lire la vidéo")
        playButton.addAction(UIAction { [weak self] _ in self?.togglePlayback() }, for: .touchUpInside)
        playButton.isHidden = true
        clipView.addSubview(playButton)

        isAccessibilityElement = true
        accessibilityTraits = .image
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let observer = endObserver { NotificationCenter.default.removeObserver(observer) }
        player?.pause()
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stopPlayback() }
    }

    private func configureStamp(_ label: InsetLabel, text: String, color: UIColor, rotation: CGFloat) {
        label.text = text
        label.font = ThemeManager.roundedFont(size: 24, weight: .heavy)
        label.textColor = color
        label.textAlignment = .center
        label.backgroundColor = UIColor.black.withAlphaComponent(0.28)
        label.layer.borderColor = color.cgColor
        label.layer.borderWidth = 4
        label.layer.cornerRadius = 10
        label.layer.cornerCurve = .continuous
        label.clipsToBounds = true
        label.insets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
        label.transform = CGAffineTransform(rotationAngle: rotation)
    }

    // MARK: - Chargement

    func load(item: MediaItem) {
        stopPlayback()
        currentID = item.id
        currentItem = item
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
            self.requestID = nil
        }
        imageView.image = nil
        resetZoom()
        spinner.startAnimating()
        setPlayIcon(playing: false)
        playButton.isHidden = !item.isVideo
        playButton.alpha = 1

        dateLabel.text = item.dateText
        detailLabel.text = item.isVideo ? "\(L("Vidéo")) · \(item.infoLine)" : item.infoLine

        if let title = item.kindTitle {
            kindPill.isHidden = false
            kindLabel.text = title
            let config = UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
            kindIcon.image = UIImage(systemName: item.kindSymbol ?? "photo", withConfiguration: config)
        } else {
            kindPill.isHidden = true
        }

        let maxDimension = max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) * UIScreen.main.scale
        requestID = PhotoLibraryService.shared.requestFullImage(for: item.id,
                                                               targetSize: CGSize(width: maxDimension, height: maxDimension)) { [weak self] image in
            guard let self = self, self.currentID == item.id else { return }
            self.spinner.stopAnimating()
            self.imageView.image = image
        }

        accessibilityLabel = item.kindTitle ?? L("Photo")
        accessibilityValue = item.detailText
        accessibilityCustomActions = isAccessibilityElement ? makeAccessibilityActions() : nil
    }

    /// Active ou désactive la carte pour VoiceOver (la carte arrière n'est pas lue).
    func setInteractiveAccessibilityEnabled(_ enabled: Bool) {
        isAccessibilityElement = enabled
        accessibilityElementsHidden = !enabled
        accessibilityCustomActions = enabled ? makeAccessibilityActions() : nil
    }

    private func makeAccessibilityActions() -> [UIAccessibilityCustomAction] {
        let keep = UIAccessibilityCustomAction(name: L("Garder")) { [weak self] _ in
            self?.onDecision?(true)
            return true
        }
        let delete = UIAccessibilityCustomAction(name: L("Supprimer")) { [weak self] _ in
            self?.onDecision?(false)
            return true
        }
        var actions = [keep, delete]
        if currentItem?.isVideo == true {
            let play = UIAccessibilityCustomAction(name: L("Lire la vidéo")) { [weak self] _ in
                self?.togglePlayback()
                return true
            }
            actions.append(play)
        }
        return actions
    }

    // MARK: - Lecture vidéo

    private func setPlayIcon(playing: Bool) {
        let symbol = playing ? "pause.fill" : "play.fill"
        playButton.setImage(UIImage(systemName: symbol,
                                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 26, weight: .bold)),
                            for: .normal)
        playButton.accessibilityLabel = playing ? L("Pause") : L("Lire la vidéo")
    }

    /// Lance, met en pause ou reprend la lecture de la vidéo de la carte.
    func togglePlayback() {
        guard let item = currentItem, item.isVideo else { return }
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
                guard let playerItem = playerItem, self.currentID == item.id else { return }
                let player = AVPlayer(playerItem: playerItem)
                let layer = AVPlayerLayer(player: player)
                layer.videoGravity = .resizeAspect
                layer.frame = self.scrollView.frame
                self.clipView.layer.insertSublayer(layer, below: self.gradientLayer)
                self.player = player
                self.playerLayer = layer
                self.endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
                                                                          object: playerItem, queue: .main) { [weak self] _ in
                    self?.stopPlayback()
                }
                player.play()
                self.setPlayIcon(playing: true)
                self.clipView.bringSubviewToFront(self.playButton)
            }
        }
    }

    /// Arrête la lecture et retire le lecteur (changement de carte, fermeture).
    func stopPlayback() {
        if let observer = endObserver {
            NotificationCenter.default.removeObserver(observer)
            endObserver = nil
        }
        player?.pause()
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        player = nil
        isLoadingPlayer = false
        if currentItem?.isVideo == true {
            setPlayIcon(playing: false)
            playButton.isHidden = false
            playButton.alpha = 1
        }
    }

    func resetZoom() {
        scrollView.setZoomScale(1, animated: false)
        scrollView.panGestureRecognizer.isEnabled = false
    }

    func setKeepStampAlpha(_ value: CGFloat) {
        keepStamp.alpha = min(max(value, 0), 1)
    }

    func setDeleteStampAlpha(_ value: CGFloat) {
        deleteStamp.alpha = min(max(value, 0), 1)
    }

    // MARK: - Zoom

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        scrollView.panGestureRecognizer.isEnabled = scrollView.zoomScale > 1.01
    }

    // MARK: - Disposition

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width
        let height = bounds.height
        clipView.frame = bounds
        scrollView.frame = clipView.bounds
        if scrollView.zoomScale <= 1.01 {
            imageView.frame = scrollView.bounds
        }
        gradientLayer.frame = CGRect(x: 0, y: height * 0.66, width: width, height: height * 0.34)

        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
        let inset: CGFloat = 16
        let detailHeight = detailLabel.intrinsicContentSize.height
        let dateHeight = dateLabel.intrinsicContentSize.height
        detailLabel.frame = CGRect(x: inset, y: height - inset - detailHeight, width: width - inset * 2, height: detailHeight)
        dateLabel.frame = CGRect(x: inset, y: detailLabel.frame.minY - 2 - dateHeight, width: width - inset * 2, height: dateHeight)

        let pillSize = kindPill.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        kindPill.frame = CGRect(x: inset, y: 14, width: pillSize.width, height: pillSize.height)
        spinner.center = CGPoint(x: width / 2, y: height / 2)

        let keepSize = keepStamp.intrinsicContentSize
        keepStamp.bounds = CGRect(origin: .zero, size: keepSize)
        keepStamp.center = CGPoint(x: 16 + keepSize.width / 2, y: 18 + keepSize.height / 2)

        let deleteSize = deleteStamp.intrinsicContentSize
        deleteStamp.bounds = CGRect(origin: .zero, size: deleteSize)
        deleteStamp.center = CGPoint(x: width - 16 - deleteSize.width / 2, y: 18 + deleteSize.height / 2)

        let playSide: CGFloat = 68
        playButton.frame = CGRect(x: (width - playSide) / 2, y: (height - playSide) / 2, width: playSide, height: playSide)
        playButton.layer.cornerRadius = playSide / 2
        playerLayer?.frame = scrollView.frame
    }
}

// MARK: - Libellé avec marges intérieures

final class InsetLabel: UILabel {

    var insets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right,
                      height: size.height + insets.top + insets.bottom)
    }
}
