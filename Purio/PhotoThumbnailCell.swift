//
//  PhotoThumbnailCell.swift
//  Purio
//
//  Cellule de grille : vignette, poids, durée, badge de type, pastille de
//  sélection (tactile directement), pastille lecture pour les vidéos et
//  bouton « retirer » optionnel.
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
    private let playBadge = UIView()
    private let playIcon = UIImageView()
    private let selectionButton = ExpandedHitButton(type: .custom)
    private let removeButton = UIButton(type: .system)

    private var requestID: PHImageRequestID?
    private var representedID: String?
    private var isSelectedState = false
    private var allowsSelection = true
    private var allowsRemoval = false

    var onSelect: (() -> Void)?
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

        // Pastille lecture centrée pour les vidéos.
        playBadge.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        playBadge.layer.cornerRadius = 19
        playBadge.layer.borderWidth = 1.2
        playBadge.layer.borderColor = UIColor.white.withAlphaComponent(0.7).cgColor
        playBadge.isUserInteractionEnabled = false
        playIcon.image = UIImage(systemName: "play.fill",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold))
        playIcon.tintColor = .white
        playIcon.contentMode = .center
        playBadge.addSubview(playIcon)
        contentView.addSubview(playBadge)

        // Pastille de sélection : bouton tactile direct (zone élargie).
        selectionButton.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        selectionButton.layer.cornerRadius = 14
        selectionButton.layer.borderWidth = 2
        selectionButton.layer.borderColor = UIColor.white.cgColor
        selectionButton.tintColor = .white
        selectionButton.hitOutset = 10
        selectionButton.isAccessibilityElement = false
        selectionButton.setImage(UIImage(systemName: "checkmark",
                                         withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)),
                                 for: .normal)
        selectionButton.imageView?.contentMode = .center
        selectionButton.contentHorizontalAlignment = .center
        selectionButton.contentVerticalAlignment = .center
        selectionButton.addTarget(self, action: #selector(selectionTapped), for: .touchUpInside)
        contentView.addSubview(selectionButton)

        removeButton.backgroundColor = UIColor(white: 1, alpha: 0.92)
        removeButton.tintColor = UIColor(white: 0.15, alpha: 1)
        removeButton.layer.cornerRadius = 14
        removeButton.layer.shadowColor = UIColor.black.cgColor
        removeButton.layer.shadowOpacity = 0.25
        removeButton.layer.shadowRadius = 3
        removeButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        removeButton.setImage(UIImage(systemName: "xmark",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)), for: .normal)
        removeButton.imageView?.contentMode = .center
        removeButton.contentHorizontalAlignment = .center
        removeButton.contentVerticalAlignment = .center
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
        playBadge.isHidden = true
        onRemove = nil
        onSelect = nil
        accessibilityCustomActions = nil
    }

    // MARK: - Configuration

    func configure(with item: MediaItem, selected: Bool, allowsSelection: Bool, allowsRemoval: Bool = false) {
        representedID = item.id
        isSelectedState = selected
        self.allowsSelection = allowsSelection
        self.allowsRemoval = allowsRemoval

        // Annule la requête précédente et vide l'ancienne image avant la nouvelle :
        // configure() peut être rappelé sur une cellule déjà utilisée (reloadItems).
        if let requestID = requestID {
            PhotoLibraryService.shared.cancelImageRequest(requestID)
            self.requestID = nil
        }
        imageView.image = nil
        placeholderIcon.isHidden = false

        sizeLabel.text = item.bytesText
        durationLabel.text = item.isVideo ? item.durationText : nil

        if let symbol = item.kindSymbol {
            kindBadge.isHidden = false
            kindIcon.image = UIImage(systemName: symbol,
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold))
        } else {
            kindBadge.isHidden = true
        }

        playBadge.isHidden = !item.isVideo
        selectionButton.isHidden = !allowsSelection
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
            let actionName = selected ? L("Désélectionner") : L("Sélectionner")
            accessibilityCustomActions = [UIAccessibilityCustomAction(name: actionName) { [weak self] _ in
                self?.onSelect?()
                return true
            }]
        } else {
            accessibilityTraits = .image
            accessibilityCustomActions = nil
        }
    }

    private func refreshSelectionAppearance() {
        if isSelectedState && allowsSelection {
            let fill = ThemeManager.shared.accentFillColor
            let onAccent = ThemeManager.shared.accentForegroundColor
            selectionButton.backgroundColor = fill
            selectionButton.layer.borderColor = fill.cgColor
            selectionButton.tintColor = onAccent
            selectionButton.setImage(UIImage(systemName: "checkmark",
                                             withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)),
                                     for: .normal)
            contentView.layer.borderWidth = 2.5
            contentView.layer.borderColor = fill.cgColor
        } else if allowsSelection {
            selectionButton.backgroundColor = UIColor.black.withAlphaComponent(0.25)
            selectionButton.layer.borderColor = UIColor.white.cgColor
            selectionButton.tintColor = .white
            selectionButton.setImage(nil, for: .normal)
            contentView.layer.borderWidth = 0
            contentView.layer.borderColor = UIColor.clear.cgColor
        } else {
            contentView.layer.borderWidth = 0
            contentView.layer.borderColor = UIColor.clear.cgColor
        }
    }

    @objc private func selectionTapped() {
        onSelect?()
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

        let playSide: CGFloat = 38
        playBadge.frame = CGRect(x: (width - playSide) / 2, y: (height - playSide) / 2, width: playSide, height: playSide)
        playBadge.layer.cornerRadius = playSide / 2
        playIcon.frame = CGRect(x: 1, y: 0, width: playSide, height: playSide)

        selectionButton.frame = CGRect(x: width - 35, y: 6, width: 28, height: 28)
        selectionButton.layer.cornerRadius = 14
        removeButton.frame = CGRect(x: width - 35, y: 7, width: 28, height: 28)
    }
}
