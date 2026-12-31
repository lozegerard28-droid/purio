//
//  UIComponents.swift
//  Purio
//
//  Briques d'interface communes : pastilles d'icône, cartes arrondies,
//  boutons, chips, états vides, toast et voile de progression.
//

import UIKit

// MARK: - Fabrique de libellés

enum UIFactory {

    static func titleLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = ThemeManager.roundedFont(size: 32, weight: .bold)
        label.textColor = .label
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func sectionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = ThemeManager.roundedFont(size: 19, weight: .bold)
        label.textColor = .label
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
        view.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        view.heightAnchor.constraint(equalToConstant: 0.7).isActive = true
        return view
    }
}

// MARK: - Pastille d'icône

final class IconBadgeView: UIView {

    private let imageView = UIImageView()
    private let badgeSize: CGFloat

    init(symbol: String, tint: UIColor, background: UIColor? = nil, size: CGFloat = 38) {
        badgeSize = size
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = background ?? tint.withAlphaComponent(0.14)
        layer.cornerRadius = size / 2
        layer.cornerCurve = .continuous
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .center
        let config = UIImage.SymbolConfiguration(pointSize: size * 0.44, weight: .semibold)
        imageView.image = UIImage(systemName: symbol, withConfiguration: config)
        imageView.tintColor = tint
        addSubview(imageView)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: size),
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Met à jour la couleur (changement de couleur d'accent).
    func setTint(_ tint: UIColor, background: UIColor? = nil) {
        backgroundColor = background ?? tint.withAlphaComponent(0.14)
        imageView.tintColor = tint
    }
}

/// Les écrans qui changent de couleurs avec l'accent implémentent ce protocole.
protocol ThemeRefreshable: AnyObject {
    func applyTheme()
}

// MARK: - Carte arrondie

class CardView: UIView {

    init(radius: CGFloat = 16) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = ThemeManager.shared.cardColor
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.borderWidth = 0.7
        updateBorder()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func updateBorder() {
        layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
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

// MARK: - Boutons

final class ActionButton: UIButton {

    enum Style {
        case primary
        case destructive
        case tonal
        case outline
    }

    let style: Style

    init(style: Style, title: String, symbol: String? = nil, height: CGFloat = 52) {
        self.style = style
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        titleLabel?.font = ThemeManager.roundedFont(size: 16, weight: .semibold)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.75
        setTitle(title, for: .normal)
        if let symbol = symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
            setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
            contentEdgeInsets = UIEdgeInsets(top: 0, left: 18, bottom: 0, right: 18)
            imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 8)
            titleEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 0)
        } else {
            contentEdgeInsets = UIEdgeInsets(top: 0, left: 18, bottom: 0, right: 18)
        }
        heightAnchor.constraint(equalToConstant: height).isActive = true
        applyStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.82 : (isEnabled ? 1.0 : 0.45) }
    }

    override var isEnabled: Bool {
        didSet { alpha = isEnabled ? 1.0 : 0.45 }
    }

    func setTitleText(_ text: String) {
        setTitle(text, for: .normal)
    }

    func applyStyle() {
        switch style {
        case .primary:
            backgroundColor = ThemeManager.shared.accentColor
            setTitleColor(.white, for: .normal)
            tintColor = .white
            layer.borderWidth = 0
        case .destructive:
            backgroundColor = ThemeManager.shared.destructiveColor
            setTitleColor(.white, for: .normal)
            tintColor = .white
            layer.borderWidth = 0
        case .tonal:
            backgroundColor = ThemeManager.shared.softAccentColor
            setTitleColor(ThemeManager.shared.accentColor, for: .normal)
            tintColor = ThemeManager.shared.accentColor
            layer.borderWidth = 0
        case .outline:
            backgroundColor = .clear
            setTitleColor(.label, for: .normal)
            tintColor = ThemeManager.shared.accentColor
            layer.borderWidth = 1
            layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if style == .outline {
            layer.borderColor = ThemeManager.shared.cardBorderColor.resolvedColor(with: traitCollection).cgColor
        }
    }
}

final class ChipButton: UIButton {

    init(title: String, symbol: String? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        titleLabel?.font = ThemeManager.roundedFont(size: 14, weight: .semibold)
        setTitle(title, for: .normal)
        if let symbol = symbol {
            let config = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
            setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
            contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 14)
            imageEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 6)
            titleEdgeInsets = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 0)
        } else {
            contentEdgeInsets = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        }
        heightAnchor.constraint(equalToConstant: 36).isActive = true
        refreshStyle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isSelected: Bool {
        didSet { refreshStyle() }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.8 : 1.0 }
    }

    func refreshStyle() {
        if isSelected {
            backgroundColor = ThemeManager.shared.accentColor
            setTitleColor(.white, for: .normal)
            tintColor = .white
        } else {
            backgroundColor = ThemeManager.shared.fillColor
            setTitleColor(.label, for: .normal)
            tintColor = ThemeManager.shared.accentColor
        }
    }
}

// MARK: - État vide

final class EmptyStateView: UIView {

    private var action: (() -> Void)?

    init(symbol: String, title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.action = action
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        let stack = UIStackView()
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10

        let badge = IconBadgeView(symbol: symbol, tint: ThemeManager.shared.accentColor, size: 68)
        let titleLabel = UILabel()
        titleLabel.font = ThemeManager.roundedFont(size: 20, weight: .bold)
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
        stack.setCustomSpacing(14, after: badge)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(messageLabel)

        if let actionTitle = actionTitle, action != nil {
            let button = ActionButton(style: .tonal, title: actionTitle, height: 44)
            button.addAction(UIAction { [weak self] _ in self?.action?() }, for: .touchUpInside)
            stack.setCustomSpacing(18, after: messageLabel)
            stack.addArrangedSubview(button)
        }

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -12),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -32),
            messageLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 300)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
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
            host.view.subviews.filter { $0.tag == tag }.forEach { $0.removeFromSuperview() }

            let container = UIView()
            container.tag = tag
            container.translatesAutoresizingMaskIntoConstraints = false
            container.backgroundColor = UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(white: 0.94, alpha: 0.96)
                    : UIColor(white: 0.13, alpha: 0.94)
            }
            container.layer.cornerRadius = 20
            container.layer.cornerCurve = .continuous
            container.alpha = 0

            let label = UILabel()
            label.translatesAutoresizingMaskIntoConstraints = false
            label.text = message
            label.font = ThemeManager.roundedFont(size: 14, weight: .semibold)
            label.textColor = UIColor { traits in
                traits.userInterfaceStyle == .dark ? UIColor(white: 0.1, alpha: 1) : .white
            }
            label.numberOfLines = 0
            label.textAlignment = .center

            container.addSubview(label)
            host.view.addSubview(container)
            NSLayoutConstraint.activate([
                label.topAnchor.constraint(equalTo: container.topAnchor, constant: 11),
                label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -11),
                label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 18),
                label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -18),
                container.centerXAnchor.constraint(equalTo: host.centerXAnchor),
                container.leadingAnchor.constraint(greaterThanOrEqualTo: host.leadingAnchor, constant: 24),
                container.trailingAnchor.constraint(lessThanOrEqualTo: host.trailingAnchor, constant: -24),
                container.bottomAnchor.constraint(equalTo: host.safeAreaLayoutGuide.bottomAnchor, constant: -92)
            ])

            UIView.animate(withDuration: 0.22, animations: { container.alpha = 1 })
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) {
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
        backgroundColor = ThemeManager.shared.backgroundColor.withAlphaComponent(0.97)

        let card = CardView(radius: 20)
        card.backgroundColor = ThemeManager.shared.cardColor
        addSubview(card)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = ThemeManager.shared.accentColor
        spinner.startAnimating()

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = ThemeManager.roundedFont(size: 18, weight: .bold)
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
        progressView.trackTintColor = .tertiarySystemFill
        progressView.isHidden = true

        let stack = UIStackView(arrangedSubviews: [spinner, titleLabel, detailLabel, progressView])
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

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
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
            cancelButton.contentEdgeInsets = UIEdgeInsets(top: 9, left: 22, bottom: 9, right: 22)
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
