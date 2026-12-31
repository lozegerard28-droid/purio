//
//  SwipeCardView.swift
//  Purio
//
//  Carte plein écran du balayage : photo ou vidéo (vignette), zoom par
//  pincement, date et poids, badge de type, tampons « GARDER » / « SUPPRIMER ».
//

import UIKit
import Photos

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

    private var requestID: PHImageRequestID?
    private var currentID: String?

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

        isAccessibilityElement = true
        accessibilityTraits = .image
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
        }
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
        currentID = item.id
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
            self.requestID = nil
        }
        imageView.image = nil
        resetZoom()
        spinner.startAnimating()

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
