//
//  LaunchSplashView.swift
//  Purio
//
//  Animation de lancement (uniquement au démarrage à froid) : le logo Purio
//  apparaît au centre et zoome en révélant l'app derrière. Respecte
//  « Réduire les animations » (simple fondu court).
//

import UIKit

final class LaunchSplashView: UIView {

    private let backdropLayer = CAGradientLayer()
    private let glowLayer = CAGradientLayer()
    private let contentStack = UIStackView()
    private let logoContainer = UIView()
    private var didFinish = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = true
        clipsToBounds = true

        backdropLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        backdropLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        backdropLayer.colors = [
            UIColor(red: 0.38, green: 0.78, blue: 1.00, alpha: 1).cgColor,
            UIColor(red: 0.16, green: 0.62, blue: 0.98, alpha: 1).cgColor,
            UIColor(red: 0.05, green: 0.42, blue: 0.90, alpha: 1).cgColor
        ]
        layer.addSublayer(backdropLayer)

        glowLayer.type = .radial
        glowLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        glowLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        glowLayer.colors = [
            UIColor.white.withAlphaComponent(0.34).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor
        ]
        layer.addSublayer(glowLayer)

        // Logo
        logoContainer.translatesAutoresizingMaskIntoConstraints = false
        logoContainer.layer.cornerRadius = 30
        logoContainer.layer.cornerCurve = .continuous
        logoContainer.layer.shadowColor = UIColor.black.cgColor
        logoContainer.layer.shadowOpacity = 0.28
        logoContainer.layer.shadowRadius = 24
        logoContainer.layer.shadowOffset = CGSize(width: 0, height: 14)
        logoContainer.layer.shadowPath = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 124, height: 124), cornerRadius: 30).cgPath

        if let logo = PurioAssets.logo {
            let imageView = UIImageView(image: logo)
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.layer.cornerRadius = 30
            imageView.layer.cornerCurve = .continuous
            logoContainer.addSubview(imageView)
            NSLayoutConstraint.activate([
                imageView.topAnchor.constraint(equalTo: logoContainer.topAnchor),
                imageView.bottomAnchor.constraint(equalTo: logoContainer.bottomAnchor),
                imageView.leadingAnchor.constraint(equalTo: logoContainer.leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: logoContainer.trailingAnchor)
            ])
        } else {
            let gradient = CAGradientLayer()
            gradient.frame = CGRect(x: 0, y: 0, width: 124, height: 124)
            gradient.cornerRadius = 30
            gradient.cornerCurve = .continuous
            gradient.colors = [
                UIColor.white.withAlphaComponent(0.98).cgColor,
                UIColor(white: 0.90, alpha: 1).cgColor
            ]
            gradient.startPoint = CGPoint(x: 0, y: 0)
            gradient.endPoint = CGPoint(x: 1, y: 1)
            logoContainer.layer.addSublayer(gradient)
            let icon = UIImageView(image: UIImage(systemName: "photo.on.rectangle.angled",
                                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 56, weight: .semibold)))
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.tintColor = UIColor(red: 0.10, green: 0.55, blue: 0.98, alpha: 1)
            icon.contentMode = .center
            logoContainer.addSubview(icon)
            NSLayoutConstraint.activate([
                icon.centerXAnchor.constraint(equalTo: logoContainer.centerXAnchor),
                icon.centerYAnchor.constraint(equalTo: logoContainer.centerYAnchor)
            ])
        }

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Purio"
        titleLabel.font = ThemeManager.roundedFont(size: 34, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center

        let taglineLabel = UILabel()
        taglineLabel.translatesAutoresizingMaskIntoConstraints = false
        taglineLabel.text = L("Vos photos, en pleine clarté.")
        taglineLabel.font = ThemeManager.roundedFont(size: 15, weight: .medium)
        taglineLabel.textColor = UIColor.white.withAlphaComponent(0.88)
        taglineLabel.textAlignment = .center
        taglineLabel.numberOfLines = 0

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .center
        contentStack.spacing = 8
        contentStack.addArrangedSubview(logoContainer)
        contentStack.setCustomSpacing(22, after: logoContainer)
        contentStack.addArrangedSubview(titleLabel)
        contentStack.setCustomSpacing(4, after: titleLabel)
        contentStack.addArrangedSubview(taglineLabel)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            logoContainer.widthAnchor.constraint(equalToConstant: 124),
            logoContainer.heightAnchor.constraint(equalToConstant: 124),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -12),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28)
        ])

        // État de départ de l'animation : logo réduit et invisible, textes en attente.
        if ThemeManager.shared.animationsEnabled {
            logoContainer.transform = CGAffineTransform(scaleX: 0.55, y: 0.55)
            logoContainer.alpha = 0
            contentStack.arrangedSubviews.dropFirst().forEach {
                $0.alpha = 0
                $0.transform = CGAffineTransform(translationX: 0, y: 10)
            }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        backdropLayer.frame = bounds
        glowLayer.frame = CGRect(x: bounds.midX - 240, y: bounds.midY - 360, width: 480, height: 480)
    }

    // MARK: - Animation

    static func present(in window: UIWindow, completion: (() -> Void)? = nil) {
        let splash = LaunchSplashView(frame: window.bounds)
        window.addSubview(splash)
        window.bringSubviewToFront(splash)
        // Laisse une première image s'afficher avant de lancer les animations.
        DispatchQueue.main.async {
            splash.animate(completion: completion)
        }
    }

    private func animate(completion: (() -> Void)?) {
        let finish: () -> Void = { [weak self] in
            guard let self = self, !self.didFinish else {
                completion?()
                return
            }
            self.didFinish = true
            self.removeFromSuperview()
            completion?()
        }

        if !ThemeManager.shared.animationsEnabled {
            // Réduire les animations : simple fondu court, sans zoom.
            alpha = 0
            UIView.animate(withDuration: 0.22, animations: { self.alpha = 1 }) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    UIView.animate(withDuration: 0.25, animations: { self.alpha = 0 }) { _ in
                        finish()
                    }
                }
            }
            return
        }

        // 1. Le logo jaillit au centre (ressort naturel).
        UIView.animate(withDuration: 0.62, delay: 0.04,
                       usingSpringWithDamping: 0.72, initialSpringVelocity: 0.55,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            self.logoContainer.transform = .identity
            self.logoContainer.alpha = 1
        }

        // 2. Le titre et la signature apparaissent en douceur.
        UIView.animate(withDuration: 0.38, delay: 0.26,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            self.contentStack.arrangedSubviews.dropFirst().forEach {
                $0.alpha = 1
                $0.transform = .identity
            }
        }

        // 3. Le logo zoome et l'écran se dissout pour révéler l'app.
        let revealDelay = 0.92
        UIView.animate(withDuration: 0.46, delay: revealDelay,
                       options: [.curveEaseIn, .allowUserInteraction]) {
            self.logoContainer.transform = CGAffineTransform(scaleX: 2.1, y: 2.1)
            self.contentStack.arrangedSubviews.dropFirst().forEach { $0.alpha = 0 }
            self.alpha = 0
        } completion: { _ in
            finish()
        }
    }
}
