//
//  UIComponents.swift
//  Purio
//
//  Système de design : libellés, pastilles d'icône en dégradé, cartes avec
//  profondeur, boutons pleine largeur (jamais tronqués), puces, contrôle
//  segmenté, états vides, toast, voile de progression et halos d'arrière-plan.
//

import UIKit

// MARK: - Ressources

enum PurioAssets {
    /// Logo de l'app (ajouté au catalogue d'assets par la publication).
    static var logo: UIImage? {
        UIImage(named: "PurioLogo")
    }
}

// MARK: - Fabrique de libellés

enum UIFactory {

    static func titleLabel(_ text: String, size: CGFloat = 34) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = ThemeManager.roundedScaledFont(size: size, weight: .bold, textStyle: .largeTitle)
        label.textColor = .label
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func sectionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = ThemeManager.roundedScaledFont(size: 20, weight: .bold, textStyle: .title3)
        label.textColor = .label
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func eyebrowLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = ThemeManager.roundedScaledFont(size: 13, weight: .bold, textStyle: .footnote)
        label.textColor = ThemeManager.shared.secondaryLabelColor
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func subtitleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func bodyLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = .label
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func captionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func separator() -> UIView {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = UIColor.separator.withAlphaComponent(0.28)
        view.heightAnchor.constraint(equalToConstant: 0.7).isActive = true
        return view
    }

    /// Symbole SF avec un repli sûr si le symbole n'existe pas sur cet iOS.
    static func symbol(_ name: String, pointSize: CGFloat, weight: UIImage.SymbolWeight = .semibold) -> UIImage? {
        let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        if let image = UIImage(systemName: name, withConfiguration: config) { return image }
        return UIImage(systemName: "photo", withConfiguration: config)
    }

    /// Centre parfaitement l'image d'un bouton icône (horizontal et vertical).
    static func centerIcon(in button: UIButton) {
        button.contentHorizontalAlignment = .center
        button.contentVerticalAlignment = .center
        button.imageView?.contentMode = .center
        button.titleLabel?.isHidden = true
    }
}

// MARK: - Bouton à zone tactile élargie

/// Bouton dont la zone tactile peut dépasser le cadre visible (pastilles, fermeture).
class ExpandedHitButton: UIButton {
    var hitOutset: CGFloat = 10

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if isHidden || !isUserInteractionEnabled { return false }
        return bounds.insetBy(dx: -hitOutset, dy: -hitOutset).contains(point)
    }
}

// MARK: - Pastille d'icône (fond fluide : voir FluidBackgroundView.swift)

final class IconBadgeView: UIView {

    private let imageView = UIImageView()
    private let gradientLayer = CAGradientLayer()
    private let badgeSize: CGFloat
    private var tintColorValue: UIColor
    private var customBackground: UIColor?

    init(symbol: String, tint: UIColor, background: UIColor? = nil, size: CGFloat = 40) {
        badgeSize = size
        tintColorValue = tint
        customBackground = background
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        layer.cornerRadius = size * 0.34
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        gradientLayer.startPoint = CGPoint(x: 0.15, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 0.85, y: 1.0)
        layer.insertSublayer(gradientLayer, at: 0)

        // Reflet supérieur très discret pour donner du relief à la pastille.
        let highlight = UIView()
        highlight.translatesAutoresizingMaskIntoConstraints = false
        highlight.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        highlight.isUserInteractionEnabled = false
        highlight.layer.cornerRadius = size * 0.34
        addSubview(highlight)
        NSLayoutConstraint.activate([
            highlight.topAnchor.constraint(equalTo: topAnchor, constant: 0),
            highlight.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 0),
            highlight.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 0),
            highlight.heightAnchor.constraint(equalToConstant: size * 0.46)
        ])

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .center
        let config = UIImage.SymbolConfiguration(pointSize: size * 0.43, weight: .semibold)
        imageView.image = UIImage(systemName: symbol, withConfiguration: config)
            ?? UIImage(systemName: "photo", withConfiguration: config)
        imageView.tintColor = .white
        imageView.layer.zPosition = 1
        addSubview(imageView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: size),
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyColors() {
        if let background = customBackground {
            gradientLayer.colors = [background.cgColor, background.cgColor]
            imageView.tintColor = tintColorValue
            backgroundColor = .clear
        } else if ThemeManager.shared.isAccentTint(tintColorValue) {
            // Dégradé fluide fixe tricolore pour les pastilles d'accent.
            gradientLayer.colors = ThemeManager.shared.fluidGradientColors
            imageView.tintColor = ThemeManager.shared.accentForegroundColor
            backgroundColor = .clear
        } else {
            let light = tintColorValue.adjusted(by: 0.14)
            let deep = tintColorValue.adjusted(by: -0.08)
            gradientLayer.colors = [light.cgColor, tintColorValue.cgColor, deep.cgColor]
            imageView.tintColor = ThemeManager.shared.foreground(on: tintColorValue)
            backgroundColor = .clear
        }
    }

    /// Met à jour la couleur (changement de couleur d'accent).
    func setTint(_ tint: UIColor, background: UIColor? = nil) {
        tintColorValue = tint
        customBackground = background
        applyColors()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = layer.cornerRadius
    }
}

/// Pastille d'accent derrière une image libre (logo, symbole).
final class AppIconTileView: UIView {

    private let gradientLayer = CAGradientLayer()
    private let imageView = UIImageView()

    init(size: CGFloat, cornerRadius: CGFloat? = nil, image: UIImage? = nil, symbol: String? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        let radius = cornerRadius ?? size * 0.24
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        gradientLayer.startPoint = CGPoint(x: 0.1, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.9, y: 1)
        layer.addSublayer(gradientLayer)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        if let image = image {
            imageView.image = image
            addSubview(imageView)
            NSLayoutConstraint.activate([
                imageView.topAnchor.constraint(equalTo: topAnchor),
                imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
                imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: trailingAnchor)
            ])
        } else if let symbol = symbol {
            imageView.image = UIImage(systemName: symbol,
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: size * 0.44, weight: .semibold))
            imageView.contentMode = .center
            addSubview(imageView)
            NSLayoutConstraint.activate([
                imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
                imageView.centerYAnchor.constraint(equalTo: centerYAnchor)
            ])
        }

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: size)
        ])
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func applyTheme() {
        gradientLayer.colors = ThemeManager.shared.brandGradientPair
        imageView.tintColor = ThemeManager.shared.accentForegroundColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = layer.cornerRadius
    }
}

/// Les écrans qui changent de couleurs avec l'accent implémentent ce protocole.
protocol ThemeRefreshable: AnyObject {
    func applyTheme()
}

// MARK: - Carte arrondie

class CardView: UIView {

    private var radius: CGFloat

    init(radius: CGFloat = 20) {
        self.radius = radius
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.elevatedCardColor
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7
        layer.shadowColor = ThemeManager.shared.shadowColor.cgColor
        layer.shadowOpacity = 1
        layer.shadowRadius = 16
        layer.shadowOffset = CGSize(width: 0, height: 6)
        updateBorder()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func updateBorder() {
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = ThemeManager.shared.shadowColor.resolvedColor(with: traitCollection).cgColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateBorder()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateBorder()
    }
}

/// Carte colorée avec dégradé d'accent (mise en avant, tri du jour, aperçu).
final class GradientCardView: UIView {

    private let gradientLayer = CAGradientLayer()
    private let glowLayer = CAGradientLayer()
    private let radius: CGFloat

    init(radius: CGFloat = 24) {
        self.radius = radius
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(gradientLayer)
        glowLayer.type = .radial
        glowLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        glowLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(glowLayer)
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func applyTheme() {
        // Dégradé fluide fixe tricolore.
        gradientLayer.colors = ThemeManager.shared.fluidGradientColors
        glowLayer.colors = [
            UIColor.white.withAlphaComponent(0.30).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor
        ]
    }

    /** Couleur de premier plan lisible sur le dégradé tricolore. */
    var foregroundColor: UIColor { ThemeManager.shared.accentForegroundColor }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = radius
        glowLayer.frame = CGRect(x: bounds.width - 180, y: -140, width: 320, height: 320)
    }
}

// MARK: - Boutons

/// Bouton principal du système : pleine largeur, texte sur plusieurs lignes
/// si nécessaire (jamais tronqué), icône SF Symbol, dégradé et rebond au toucher.
final class ActionButton: UIButton {

    enum Style {
        case primary
        case destructive
        case tonal
        case outline
        case glass
    }

    let style: Style

    private let captionLabel = UILabel()
    private let iconView = UIImageView()
    private let contentStack = UIStackView()
    private let gradientLayer = CAGradientLayer()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private var minHeight: CGFloat
    private var symbolName: String?

    init(style: Style, title: String, symbol: String? = nil, height: CGFloat = 52) {
        self.style = style
        self.symbolName = symbol
        self.minHeight = height
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        adjustsImageWhenDisabled = false
        adjustsImageWhenHighlighted = false

        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        layer.masksToBounds = false
        // Le titre est dessiné par captionLabel uniquement (jamais par UIButton).
        titleLabel?.isHidden = true
        setTitle(nil, for: .normal)

        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        gradientLayer.cornerRadius = 18
        gradientLayer.masksToBounds = true
        layer.insertSublayer(gradientLayer, at: 0)

        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.isUserInteractionEnabled = false
        blurView.layer.cornerRadius = 18
        blurView.layer.cornerCurve = .continuous
        blurView.clipsToBounds = true
        blurView.isHidden = true
        addSubview(blurView)

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = ThemeManager.roundedScaledFont(size: 16, weight: .semibold, textStyle: .headline)
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.numberOfLines = 0
        captionLabel.lineBreakMode = .byWordWrapping
        captionLabel.textAlignment = .center
        captionLabel.text = title
        captionLabel.setContentCompressionResistancePriority(.required, for: .vertical)
        captionLabel.setContentHuggingPriority(.defaultHigh, for: .vertical)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)
        if let symbol = symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            iconView.image = UIImage(systemName: symbol, withConfiguration: config)
                ?? UIImage(systemName: "sparkles", withConfiguration: config)
            iconView.isHidden = false
        } else {
            iconView.isHidden = true
        }

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = 8
        contentStack.isUserInteractionEnabled = false
        contentStack.addArrangedSubview(iconView)
        contentStack.addArrangedSubview(captionLabel)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: height),
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -16),
            contentStack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 11),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -11)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        applyStyle()
        // V1.7.0 : le bouton suit immédiatement la couleur et l'opacité choisies.
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleThemeChange() {
        applyStyle()
    }

    override func setTitle(_ title: String?, for state: UIControl.State) {
        // Ne jamais appeler super.setTitle : le titre intégral de UIButton se
        // superposerait au captionLabel (texte affiché deux fois).
        guard let title = title, state == .normal else { return }
        captionLabel.text = title
        accessibilityLabel = title
        invalidateIntrinsicContentSize()
    }

    override var isHighlighted: Bool {
        didSet {
            guard isEnabled else { return }
            if ThemeManager.shared.animationsEnabled {
                UIView.animate(withDuration: 0.16, delay: 0,
                               options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut]) {
                    self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.965, y: 0.965) : .identity
                    self.alpha = self.isHighlighted ? 0.9 : 1.0
                }
            } else {
                transform = .identity
                alpha = isHighlighted ? 0.82 : 1.0
            }
        }
    }

    override var isEnabled: Bool {
        didSet { alpha = isEnabled ? 1.0 : 0.42 }
    }

    override var intrinsicContentSize: CGSize {
        let fit = contentStack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        return CGSize(width: fit.width + 32, height: max(minHeight, fit.height + 22))
    }

    func setTitleText(_ text: String) {
        captionLabel.text = text
        accessibilityLabel = text
        invalidateIntrinsicContentSize()
    }

    func setSymbol(_ name: String?) {
        if let name = name {
            let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            iconView.image = UIImage(systemName: name, withConfiguration: config)
                ?? UIImage(systemName: "sparkles", withConfiguration: config)
            iconView.isHidden = false
        } else {
            iconView.isHidden = true
        }
    }

    func applyStyle() {
        let theme = ThemeManager.shared
        let onAccent = theme.buttonForegroundColor
        captionLabel.textColor = onAccent
        iconView.tintColor = onAccent
        blurView.isHidden = true
        layer.shadowOpacity = 0

        switch style {
        case .primary:
            backgroundColor = .clear
            gradientLayer.isHidden = false
            gradientLayer.colors = theme.accentGradientPair
            layer.borderWidth = 0
            layer.shadowColor = theme.accentAverageColor.cgColor
            layer.shadowOpacity = theme.isDark ? 0.42 : 0.22
            layer.shadowRadius = 14
            layer.shadowOffset = CGSize(width: 0, height: 7)
        case .destructive:
            backgroundColor = .clear
            gradientLayer.isHidden = false
            gradientLayer.colors = [
                theme.destructiveColor.adjusted(by: 0.12).cgColor,
                theme.destructiveColor.cgColor,
                theme.destructiveColor.adjusted(by: -0.10).cgColor
            ]
            captionLabel.textColor = .white
            iconView.tintColor = .white
            layer.borderWidth = 0
            layer.shadowColor = theme.destructiveColor.cgColor
            layer.shadowOpacity = theme.isDark ? 0.40 : 0.26
            layer.shadowRadius = 12
            layer.shadowOffset = CGSize(width: 0, height: 6)
        case .tonal:
            backgroundColor = theme.softAccentColor
            gradientLayer.isHidden = true
            captionLabel.textColor = theme.accentColor
            iconView.tintColor = theme.accentColor
            layer.borderWidth = 0
        case .outline:
            backgroundColor = theme.elevatedCardColor
            gradientLayer.isHidden = true
            captionLabel.textColor = .label
            iconView.tintColor = theme.accentColor
            layer.borderWidth = 1
            layer.borderColor = theme.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        case .glass:
            backgroundColor = .clear
            gradientLayer.isHidden = true
            blurView.isHidden = false
            captionLabel.textColor = .label
            iconView.tintColor = theme.accentColor
            layer.borderWidth = 1
            layer.borderColor = theme.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = layer.cornerRadius
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if style == .outline || style == .glass {
            layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        }
    }
}

/// Puce sélectionnable (filtres, périodes).
final class ChipButton: UIButton {

    private let captionLabel = UILabel()
    private let iconView = UIImageView()
    private let contentStack = UIStackView()
    private let gradientLayer = CAGradientLayer()

    init(title: String, symbol: String? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 21
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        gradientLayer.cornerRadius = 21
        gradientLayer.masksToBounds = true
        layer.insertSublayer(gradientLayer, at: 0)

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .subheadline)
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.numberOfLines = 1
        captionLabel.adjustsFontSizeToFitWidth = true
        captionLabel.minimumScaleFactor = 0.8
        captionLabel.text = title
        captionLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        if let symbol = symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            iconView.image = UIImage(systemName: symbol, withConfiguration: config)
                ?? UIImage(systemName: "sparkles", withConfiguration: config)
            iconView.isHidden = false
        } else {
            iconView.isHidden = true
        }
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = 6
        contentStack.isUserInteractionEnabled = false
        contentStack.addArrangedSubview(iconView)
        contentStack.addArrangedSubview(captionLabel)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 42),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            contentStack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 6),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -6)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        refreshStyle()
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleThemeChange() {
        refreshStyle()
    }

    override var isSelected: Bool {
        didSet { refreshStyle() }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.78 : 1.0 }
    }

    override var intrinsicContentSize: CGSize {
        let fit = contentStack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        return CGSize(width: fit.width + 28, height: max(42, fit.height + 12))
    }

    func setChipTitle(_ text: String) {
        captionLabel.text = text
        accessibilityLabel = text
        invalidateIntrinsicContentSize()
    }

    func refreshStyle() {
        let theme = ThemeManager.shared
        if isSelected {
            backgroundColor = .clear
            gradientLayer.isHidden = false
            gradientLayer.colors = theme.accentGradientPair
            let onAccent = theme.buttonForegroundColor
            captionLabel.textColor = onAccent
            iconView.tintColor = onAccent
            layer.borderWidth = 0
            accessibilityTraits = [.button, .selected]
        } else {
            backgroundColor = theme.elevatedCardColor
            gradientLayer.isHidden = true
            captionLabel.textColor = .label
            iconView.tintColor = theme.accentColor
            layer.borderWidth = 0.7
            layer.borderColor = theme.cardBorderColor.resolvedColor(with: traitCollection).cgColor
            accessibilityTraits = .button
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        refreshStyle()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = layer.cornerRadius
    }
}

/// Contrôle segmenté moderne (Même jour / Plage de jours, etc.).
final class SegmentedToggleView: UIView {

    struct Item {
        let title: String
        let symbol: String?
    }

    var onChange: ((Int) -> Void)?

    private(set) var selectedIndex: Int
    private let items: [Item]
    private var segments: [SegmentButton] = []
    private let stack = UIStackView()

    init(items: [Item], selectedIndex: Int = 0) {
        self.items = items
        self.selectedIndex = selectedIndex
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.fillColor
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = 4
        addSubview(stack)

        for (index, item) in items.enumerated() {
            let segment = SegmentButton(title: item.title, symbol: item.symbol)
            segment.isSelected = index == selectedIndex
            segment.addAction(UIAction { [weak self] _ in self?.tapped(index) }, for: .touchUpInside)
            segments.append(segment)
            stack.addArrangedSubview(segment)
        }

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 52)
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func tapped(_ index: Int) {
        guard index != selectedIndex, index >= 0, index < items.count else { return }
        ThemeManager.shared.selectionHaptic()
        selectedIndex = index
        refresh()
        onChange?(index)
    }

    func select(_ index: Int, notify: Bool = false) {
        guard index >= 0, index < items.count, index != selectedIndex else { return }
        selectedIndex = index
        refresh()
        if notify { onChange?(index) }
    }

    func refresh() {
        for (index, segment) in segments.enumerated() {
            segment.isSelected = index == selectedIndex
        }
    }

    func applyTheme() {
        backgroundColor = ThemeManager.shared.trackColor
        segments.forEach { $0.applyTheme() }
    }
}

/// Segment individuel du contrôle segmenté.
final class SegmentButton: UIControl {

    private let captionLabel = UILabel()
    private let iconView = UIImageView()
    private let contentStack = UIStackView()
    private let gradientLayer = CAGradientLayer()

    override var isSelected: Bool {
        didSet { refreshStyle() }
    }

    init(title: String, symbol: String?) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        gradientLayer.cornerRadius = 12
        gradientLayer.masksToBounds = true
        layer.insertSublayer(gradientLayer, at: 0)

        captionLabel.translatesAutoresizingMaskIntoConstraints = false
        captionLabel.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .subheadline)
        captionLabel.adjustsFontForContentSizeCategory = true
        captionLabel.numberOfLines = 0
        captionLabel.textAlignment = .center
        captionLabel.text = title
        captionLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)
        if let symbol = symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            iconView.image = UIImage(systemName: symbol, withConfiguration: config)
            iconView.isHidden = iconView.image == nil
        } else {
            iconView.isHidden = true
        }

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .horizontal
        contentStack.alignment = .center
        contentStack.spacing = 6
        contentStack.isUserInteractionEnabled = false
        contentStack.addArrangedSubview(iconView)
        contentStack.addArrangedSubview(captionLabel)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 6),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -6),
            contentStack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 4),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -4)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        refreshStyle()
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeChange),
                                               name: .didUpdateAppSettings, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleThemeChange() {
        refreshStyle()
    }

    override var intrinsicContentSize: CGSize {
        let fit = contentStack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        return CGSize(width: fit.width + 12, height: max(44, fit.height + 8))
    }

    func refreshStyle() {
        let theme = ThemeManager.shared
        if isSelected {
            backgroundColor = .clear
            gradientLayer.isHidden = false
            gradientLayer.colors = theme.accentGradientPair
            let onAccent = theme.buttonForegroundColor
            captionLabel.textColor = onAccent
            iconView.tintColor = onAccent
            layer.shadowColor = theme.accentFillColor.cgColor
            layer.shadowOpacity = theme.isDark ? 0.40 : 0.24
            layer.shadowRadius = 8
            layer.shadowOffset = CGSize(width: 0, height: 3)
            accessibilityTraits = [.button, .selected]
        } else {
            backgroundColor = .clear
            gradientLayer.isHidden = true
            captionLabel.textColor = ThemeManager.shared.secondaryLabelColor
            iconView.tintColor = ThemeManager.shared.secondaryLabelColor
            layer.shadowOpacity = 0
            accessibilityTraits = .button
        }
    }

    func applyTheme() {
        refreshStyle()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = layer.cornerRadius
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1.0 }
    }
}

// MARK: - État vide

final class EmptyStateView: UIView {

    private var action: (() -> Void)?
    private var badge: IconBadgeView?

    init(symbol: String, title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.action = action
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10

        let badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 84)
        self.badge = badge
        let titleLabel = UILabel()
        titleLabel.font = ThemeManager.roundedScaledFont(size: 22, weight: .bold, textStyle: .title2)
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        let messageLabel = UILabel()
        messageLabel.font = .preferredFont(forTextStyle: .subheadline)
        messageLabel.textColor = .secondaryLabel
        messageLabel.text = message
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0

        stack.addArrangedSubview(badge)
        stack.setCustomSpacing(18, after: badge)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(messageLabel)

        if let actionTitle = actionTitle, action != nil {
            let button = ActionButton(style: .tonal, title: actionTitle, height: 48)
            button.addAction(UIAction { [weak self] _ in self?.action?() }, for: .touchUpInside)
            stack.setCustomSpacing(20, after: messageLabel)
            stack.addArrangedSubview(button)
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
        }

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -12),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
            messageLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 310)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func applyTheme() {
        badge?.setTint(ThemeManager.shared.accentColor)
    }
}

// MARK: - Toast

enum Toast {

    private static let tag = 771_230

    static func show(_ message: String, in view: UIView) {
        DispatchQueue.main.async {
            let window = view.window ?? UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .flatMap({ $0.windows })
                .first(where: { $0.isKeyWindow })
            guard let host = window else { return }
            host.subviews.filter { $0.tag == tag }.forEach { $0.removeFromSuperview() }

            let container = UIView()
            container.tag = tag
            container.translatesAutoresizingMaskIntoConstraints = false
            container.backgroundColor = UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(white: 0.94, alpha: 0.97)
                    : UIColor(white: 0.11, alpha: 0.95)
            }
            container.layer.cornerRadius = 22
            container.layer.cornerCurve = .continuous
            container.layer.shadowColor = UIColor.black.cgColor
            container.layer.shadowOpacity = 0.25
            container.layer.shadowRadius = 16
            container.layer.shadowOffset = CGSize(width: 0, height: 8)
            container.alpha = 0

            let icon = UIImageView(image: UIImage(systemName: "checkmark.circle.fill",
                                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)))
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.tintColor = ThemeManager.shared.accentLightColor
            icon.setContentHuggingPriority(.required, for: .horizontal)
            icon.setContentCompressionResistancePriority(.required, for: .horizontal)

            let label = UILabel()
            label.translatesAutoresizingMaskIntoConstraints = false
            label.text = message
            label.font = ThemeManager.roundedScaledFont(size: 14, weight: .semibold, textStyle: .footnote)
            label.adjustsFontForContentSizeCategory = true
            label.textColor = UIColor { traits in
                traits.userInterfaceStyle == .dark ? UIColor(white: 0.1, alpha: 1) : .white
            }
            label.numberOfLines = 0
            label.textAlignment = .left

            let row = UIStackView(arrangedSubviews: [icon, label])
            row.translatesAutoresizingMaskIntoConstraints = false
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 8
            container.addSubview(row)
            host.addSubview(container)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
                row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),
                row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
                row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
                container.centerXAnchor.constraint(equalTo: host.centerXAnchor),
                container.leadingAnchor.constraint(greaterThanOrEqualTo: host.leadingAnchor, constant: 24),
                container.trailingAnchor.constraint(lessThanOrEqualTo: host.trailingAnchor, constant: -24),
                container.bottomAnchor.constraint(equalTo: host.safeAreaLayoutGuide.bottomAnchor, constant: -96)
            ])

            if ThemeManager.shared.animationsEnabled {
                container.transform = CGAffineTransform(translationX: 0, y: 14).scaledBy(x: 0.96, y: 0.96)
                UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0.5,
                               options: [.allowUserInteraction]) {
                    container.alpha = 1
                    container.transform = .identity
                }
            } else {
                container.alpha = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                UIView.animate(withDuration: 0.25, animations: { container.alpha = 0 }) { _ in
                    container.removeFromSuperview()
                }
            }
        }
    }
}

// MARK: - Voile de progression

final class ProgressOverlay: UIView {

    private let spinner = UIActivityIndicatorView(style: .large)
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let cancelButton = UIButton(type: .system)
    private var onCancel: (() -> Void)?

    init(title: String, detail: String?, cancellable: Bool, onCancel: (() -> Void)?) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        self.onCancel = onCancel
        backgroundColor = ThemeManager.shared.backgroundColor.withAlphaComponent(0.86)

        let card = CardView(radius: 26)
        addSubview(card)

        let badge = IconBadgeView(symbol: "sparkles", tint: ThemeManager.shared.accentColor, size: 54)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = ThemeManager.shared.accentColor
        spinner.startAnimating()

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 19, weight: .bold, textStyle: .headline)
        titleLabel.textColor = .label
        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = .secondaryLabel
        detailLabel.text = detail
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 0
        detailLabel.isHidden = detail == nil

        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.progressTintColor = ThemeManager.shared.accentColor
        progressView.trackTintColor = ThemeManager.shared.trackColor
        progressView.isHidden = true

        let stack = UIStackView(arrangedSubviews: [badge, titleLabel, detailLabel, progressView, spinner])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        card.addSubview(stack)

        var constraints: [NSLayoutConstraint] = [
            card.centerXAnchor.constraint(equalTo: centerXAnchor),
            card.centerYAnchor.constraint(equalTo: centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 320),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 26),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            progressView.widthAnchor.constraint(equalToConstant: 220)
        ]

        if cancellable {
            cancelButton.translatesAutoresizingMaskIntoConstraints = false
            cancelButton.setTitle(L("Annuler"), for: .normal)
            cancelButton.titleLabel?.font = ThemeManager.roundedFont(size: 15, weight: .semibold)
            cancelButton.setTitleColor(ThemeManager.shared.accentColor, for: .normal)
            cancelButton.backgroundColor = ThemeManager.shared.softAccentColor
            cancelButton.layer.cornerRadius = 16
            cancelButton.layer.cornerCurve = .continuous
            cancelButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 24, bottom: 10, right: 24)
            cancelButton.addAction(UIAction { [weak self] _ in
                self?.onCancel?()
                self?.dismiss()
            }, for: .touchUpInside)
            stack.addArrangedSubview(cancelButton)
        }

        NSLayoutConstraint.activate(constraints)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @discardableResult
    static func show(in view: UIView, title: String, detail: String? = nil,
                     cancellable: Bool = true, onCancel: (() -> Void)? = nil) -> ProgressOverlay {
        let overlay = ProgressOverlay(title: title, detail: detail, cancellable: cancellable, onCancel: onCancel)
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        return overlay
    }

    func setProgress(_ value: Double) {
        if progressView.isHidden {
            progressView.isHidden = false
            spinner.stopAnimating()
            spinner.isHidden = true
        }
        progressView.setProgress(Float(min(max(value, 0), 1)), animated: true)
        let percent = Int((min(max(value, 0), 1) * 100).rounded())
        detailLabel.isHidden = false
        detailLabel.text = LF("%d %% analysé", percent)
    }

    func setDetail(_ text: String) {
        detailLabel.text = text
        detailLabel.isHidden = false
    }

    func dismiss() {
        removeFromSuperview()
    }
}

// MARK: - Petite étiquette (statistiques)

final class PillTagView: UIView {

    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let stack = UIStackView()
    private var tintValue: UIColor
    private let filled: Bool

    init(symbol: String? = nil, text: String, tint: UIColor = ThemeManager.shared.accentColor, filled: Bool = false) {
        tintValue = tint
        self.filled = filled
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .center
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        if let symbol = symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            iconView.image = UIImage(systemName: symbol, withConfiguration: config)
            iconView.isHidden = false
        } else {
            iconView.isHidden = true
        }

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedScaledFont(size: 12.5, weight: .semibold, textStyle: .caption1)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.text = text
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.8

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 5
        stack.isUserInteractionEnabled = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleLabel)
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 28),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10)
        ])
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setText(_ text: String) {
        titleLabel.text = text
    }

    func setTint(_ tint: UIColor) {
        tintValue = tint
        applyColors()
    }

    private func applyColors() {
        if filled {
            backgroundColor = tintValue
            let onAccent = ThemeManager.shared.foreground(on: tintValue)
            titleLabel.textColor = onAccent
            iconView.tintColor = onAccent
        } else {
            backgroundColor = tintValue.withAlphaComponent(ThemeManager.shared.isDark ? 0.26 : 0.14)
            titleLabel.textColor = tintValue
            iconView.tintColor = tintValue
        }
    }
}
