//
//  PhotoThumbnailCell.swift
//  Purio
//
//  Cellule de grille : vignette, poids, durée, badge de type, sélection
//  et bouton « retirer » optionnel.
//

import UIKit
import Photos

final class PhotoThumbnailCell: UICollectionViewCell {

    static let reuseIdentifier = "PhotoThumbnailCell"

    private let imageView = UIImageView()
    private let placeholderIcon = UIImageView()
    private let bottomOverlay = UIView()
    private let gradientLayer = CAGradientLayer()
    private let sizeLabel = UILabel()
    private let durationLabel = UILabel()
    private let kindBadge = UIView()
    private let kindIcon = UIImageView()
    private let selectionCircle = UIView()
    private let selectionCheck = UIImageView()
    private let removeButton = UIButton(type: .system)

    private var requestID: PHImageRequestID?
    private var representedID: String?
    private var isSelectedState = false
    private var allowsSelection = true
    private var allowsRemoval = false

    var onRemove: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 16
        contentView.layer.cornerCurve = .continuous
        contentView.clipsToBounds = true
        contentView.backgroundColor = .tertiarySystemFill

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.backgroundColor = .clear
        contentView.addSubview(imageView)

        placeholderIcon.image = UIImage(systemName: "photo",
                                        withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular))
        placeholderIcon.tintColor = .tertiaryLabel
        placeholderIcon.contentMode = .center
        placeholderIcon.backgroundColor = .clear
        contentView.addSubview(placeholderIcon)

        bottomOverlay.isUserInteractionEnabled = false
        bottomOverlay.clipsToBounds = true
        gradientLayer.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.62).cgColor]
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        bottomOverlay.layer.addSublayer(gradientLayer)
        contentView.addSubview(bottomOverlay)

        for label in [sizeLabel, durationLabel] {
            label.font = ThemeManager.roundedFont(size: 10.5, weight: .semibold)
            label.textColor = .white
            label.textAlignment = .center
            label.layer.shadowColor = UIColor.black.cgColor
            label.layer.shadowOpacity = 0.7
            label.layer.shadowRadius = 2
            label.layer.shadowOffset = CGSize(width: 0, height: 1)
        }
        bottomOverlay.addSubview(sizeLabel)
        bottomOverlay.addSubview(durationLabel)

        kindBadge.backgroundColor = UIColor.black.withAlphaComponent(0.46)
        kindBadge.layer.cornerRadius = 8
        kindBadge.layer.cornerCurve = .continuous
        kindBadge.isUserInteractionEnabled = false
        kindIcon.tintColor = .white
        kindIcon.contentMode = .center
        kindBadge.addSubview(kindIcon)
        contentView.addSubview(kindBadge)

        selectionCircle.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        selectionCircle.layer.cornerRadius = 12
        selectionCircle.layer.borderWidth = 2
        selectionCircle.layer.borderColor = UIColor.white.cgColor
        selectionCircle.isUserInteractionEnabled = false
        selectionCheck.image = UIImage(systemName: "checkmark",
                                       withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))
        selectionCheck.tintColor = .white
        selectionCheck.contentMode = .center
        selectionCircle.addSubview(selectionCheck)
        contentView.addSubview(selectionCircle)

        removeButton.backgroundColor = UIColor(white: 1, alpha: 0.92)
        removeButton.tintColor = UIColor(white: 0.15, alpha: 1)
        removeButton.layer.cornerRadius = 13
        removeButton.layer.shadowColor = UIColor.black.cgColor
        removeButton.layer.shadowOpacity = 0.25
        removeButton.layer.shadowRadius = 3
        removeButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        removeButton.setImage(UIImage(systemName: "xmark",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)), for: .normal)
        removeButton.addTarget(self, action: #selector(removeTapped), for: .touchUpInside)
        contentView.addSubview(removeButton)

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
            self.requestID = nil
        }
        representedID = nil
        imageView.image = nil
        placeholderIcon.isHidden = false
        sizeLabel.text = nil
        durationLabel.text = nil
        kindBadge.isHidden = true
        onRemove = nil
    }

    // MARK: - Configuration

    func configure(with item: MediaItem, selected: Bool, allowsSelection: Bool, allowsRemoval: Bool = false) {
        representedID = item.id
        isSelectedState = selected
        self.allowsSelection = allowsSelection
        self.allowsRemoval = allowsRemoval

        placeholderIcon.isHidden = imageView.image != nil

        sizeLabel.text = item.bytesText
        durationLabel.text = item.isVideo ? item.durationText : nil

        if let symbol = item.kindSymbol {
            kindBadge.isHidden = false
            kindIcon.image = UIImage(systemName: symbol,
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold))
        } else {
            kindBadge.isHidden = true
        }

        selectionCircle.isHidden = !allowsSelection
        removeButton.isHidden = !allowsRemoval
        refreshSelectionAppearance()

        let target = CGSize(width: 320, height: 320)
        requestID = PhotoLibraryService.shared.requestImage(for: item.id, targetSize: target) { [weak self] image, _ in
            guard let self = self, self.representedID == item.id, let image = image else { return }
            self.imageView.image = image
            self.placeholderIcon.isHidden = true
        }

        accessibilityLabel = item.kindTitle ?? L("Photo")
        accessibilityValue = item.detailText
        if allowsSelection {
            accessibilityTraits = selected ? [.button, .selected] : .button
        } else {
            accessibilityTraits = .image
        }
    }

    private func refreshSelectionAppearance() {
        if isSelectedState && allowsSelection {
            selectionCircle.backgroundColor = ThemeManager.shared.accentColor
            selectionCircle.layer.borderColor = ThemeManager.shared.accentColor.cgColor
            selectionCheck.isHidden = false
            contentView.layer.borderWidth = 2.5
            contentView.layer.borderColor = ThemeManager.shared.accentColor.cgColor
        } else if allowsSelection {
            selectionCircle.backgroundColor = UIColor.black.withAlphaComponent(0.25)
            selectionCircle.layer.borderColor = UIColor.white.cgColor
            selectionCheck.isHidden = true
            contentView.layer.borderWidth = 0
            contentView.layer.borderColor = UIColor.clear.cgColor
        } else {
            contentView.layer.borderWidth = 0
            contentView.layer.borderColor = UIColor.clear.cgColor
        }
    }

    @objc private func removeTapped() {
        onRemove?()
    }

    // MARK: - Disposition

    override func layoutSubviews() {
        super.layoutSubviews()
        let bounds = contentView.bounds
        let width = bounds.width
        let height = bounds.height
        imageView.frame = bounds
        placeholderIcon.frame = CGRect(x: (width - 32) / 2, y: (height - 32) / 2, width: 32, height: 32)

        bottomOverlay.frame = CGRect(x: 0, y: height * 0.66, width: width, height: height * 0.34)
        gradientLayer.frame = bottomOverlay.bounds
        sizeLabel.sizeToFit()
        durationLabel.sizeToFit()
        let sizeHeight = sizeLabel.bounds.height
        let durationWidth = durationLabel.bounds.width
        sizeLabel.frame = CGRect(x: 6, y: bottomOverlay.bounds.height - sizeHeight - 3, width: sizeLabel.bounds.width, height: sizeHeight)
        durationLabel.frame = CGRect(x: bottomOverlay.bounds.width - durationWidth - 6, y: bottomOverlay.bounds.height - sizeHeight - 3, width: durationWidth, height: sizeHeight)

        kindBadge.frame = CGRect(x: 7, y: 7, width: 24, height: 24)
        kindIcon.frame = CGRect(x: 0, y: 0, width: 24, height: 24)
        selectionCircle.frame = CGRect(x: width - 33, y: 7, width: 26, height: 26)
        selectionCheck.frame = CGRect(x: 0, y: 0, width: 26, height: 26)
        removeButton.frame = CGRect(x: width - 35, y: 7, width: 28, height: 28)
    }
}
