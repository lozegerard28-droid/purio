//
//  LaunchSplashView.swift
//  Purio
//
//  Écran de démarrage (logo) : le fond fluide tricolore, le logo qui zoome,
//  et la barre de progression de l'initialisation réelle (photothèque, cache
//  d'analyse, doublons, photos floues, photos similaires, finalisation).
//  Respecte « Réduire les animations » (simple fondu court).
//

import UIKit

/// Barre de progression fine du démarrage : piste translucide + remplissage
/// en dégradé fluide tricolore.
private final class SplashProgressBar: UIView {

    private let fill = UIView()
    private let gradient = CAGradientLayer()
    private let trackWidth: CGFloat
    private var fillWidth: NSLayoutConstraint?
    private var fraction: CGFloat = 0

    init(width: CGFloat) {
        trackWidth = width
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        backgroundColor = UIColor.white.withAlphaComponent(0.24)
        layer.cornerRadius = 3
        layer.cornerCurve = .continuous
        clipsToBounds = true

        fill.translatesAutoresizingMaskIntoConstraints = false
        fill.isUserInteractionEnabled = false
        fill.layer.cornerRadius = 3
        fill.layer.cornerCurve = .continuous
        fill.layer.masksToBounds = true
        gradient.startPoint = CGPoint(x: 0.0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1.0, y: 0.5)
        gradient.colors = ThemeManager.shared.fluidGradientColors
        fill.layer.addSublayer(gradient)
        addSubview(fill)

        let width = fill.widthAnchor.constraint(equalToConstant: 0)
        fillWidth = width
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: trackWidth),
            heightAnchor.constraint(equalToConstant: 6),
            fill.leadingAnchor.constraint(equalTo: leadingAnchor),
            fill.topAnchor.constraint(equalTo: topAnchor),
            fill.bottomAnchor.constraint(equalTo: bottomAnchor),
            width
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = fill.bounds
        gradient.cornerRadius = 3
    }

    func setProgress(_ value: Double, animated: Bool) {
        let clamped = CGFloat(min(max(value, 0), 1))
        fraction = clamped
        fillWidth?.constant = max(6, trackWidth * clamped)
        if animated, ThemeManager.shared.animationsEnabled {
            UIView.animate(withDuration: 0.28, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.layoutIfNeeded()
            }
        } else {
            layoutIfNeeded()
        }
    }

    func refreshColors() {
        gradient.colors = ThemeManager.shared.fluidGradientColors
    }
}

final class LaunchSplashView: UIView {

    private let backdropLayer = CAGradientLayer()
    private let veilLayer = CAGradientLayer()
    private let glowLayer = CAGradientLayer()
    private let contentStack = UIStackView()
    private let logoContainer = UIView()
    private let titleLabel = UILabel()
    private let taglineLabel = UILabel()
    private let stageLabel = UILabel()
    private let progressBar = SplashProgressBar(width: 200)
    private let skipButton = UIButton(type: .system)

    private var didFinish = false
    private var didReveal = false
    private var initFinished = false
    private var startTime: CFTimeInterval = 0
    private var onComplete: (() -> Void)?
    private var onSkip: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = true
        clipsToBounds = true

        let colors = ThemeManager.shared.fluidColors
        let c0 = colors.count > 0 ? colors[0] : UIColor(red: 0.38, green: 0.78, blue: 1.00, alpha: 1)
        let c1 = colors.count > 1 ? colors[1] : UIColor(red: 0.16, green: 0.62, blue: 0.98, alpha: 1)
        let c2 = colors.count > 2 ? colors[2] : UIColor(red: 0.05, green: 0.42, blue: 0.90, alpha: 1)

        backdropLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        backdropLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        backdropLayer.colors = [c0.cgColor, c1.cgColor, c2.cgColor]
        layer.addSublayer(backdropLayer)

        // Voile doux pour garder un texte blanc lisible sur n'importe quel trio.
        veilLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        veilLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        veilLayer.colors = [
            UIColor.black.withAlphaComponent(0.18).cgColor,
            UIColor.black.withAlphaComponent(0.06).cgColor,
            UIColor.black.withAlphaComponent(0.30).cgColor
        ]
        layer.addSublayer(veilLayer)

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
            icon.tintColor = ThemeManager.shared.accentColor
            icon.contentMode = .center
            logoContainer.addSubview(icon)
            NSLayoutConstraint.activate([
                icon.centerXAnchor.constraint(equalTo: logoContainer.centerXAnchor),
                icon.centerYAnchor.constraint(equalTo: logoContainer.centerYAnchor)
            ])
        }

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Purio"
        titleLabel.font = ThemeManager.roundedFont(size: 34, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center

        taglineLabel.translatesAutoresizingMaskIntoConstraints = false
        taglineLabel.text = L("Vos photos, en pleine clarté.")
        taglineLabel.font = ThemeManager.roundedFont(size: 15, weight: .medium)
        taglineLabel.textColor = UIColor.white.withAlphaComponent(0.90)
        taglineLabel.textAlignment = .center
        taglineLabel.numberOfLines = 0

        stageLabel.translatesAutoresizingMaskIntoConstraints = false
        stageLabel.text = L("Préparation…")
        stageLabel.font = ThemeManager.roundedFont(size: 13, weight: .semibold)
        stageLabel.textColor = UIColor.white.withAlphaComponent(0.86)
        stageLabel.textAlignment = .center
        stageLabel.numberOfLines = 0

        skipButton.translatesAutoresizingMaskIntoConstraints = false
        skipButton.setTitle(L("Passer"), for: .normal)
        skipButton.titleLabel?.font = ThemeManager.roundedFont(size: 13, weight: .semibold)
        skipButton.setTitleColor(UIColor.white.withAlphaComponent(0.86), for: .normal)
        skipButton.accessibilityHint = L("L'analyse continue en arrière-plan.")
        skipButton.alpha = 0
        skipButton.isHidden = true
        skipButton.addAction(UIAction { [weak self] _ in self?.skipTapped() }, for: .touchUpInside)

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.alignment = .center
        contentStack.spacing = 8
        contentStack.addArrangedSubview(logoContainer)
        contentStack.setCustomSpacing(22, after: logoContainer)
        contentStack.addArrangedSubview(titleLabel)
        contentStack.setCustomSpacing(4, after: titleLabel)
        contentStack.addArrangedSubview(taglineLabel)
        contentStack.setCustomSpacing(26, after: taglineLabel)
        contentStack.addArrangedSubview(progressBar)
        contentStack.setCustomSpacing(8, after: progressBar)
        contentStack.addArrangedSubview(stageLabel)
        contentStack.setCustomSpacing(14, after: stageLabel)
        contentStack.addArrangedSubview(skipButton)
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            logoContainer.widthAnchor.constraint(equalToConstant: 124),
            logoContainer.heightAnchor.constraint(equalToConstant: 124),
            contentStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            contentStack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -12),
            contentStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            contentStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
            taglineLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 300)
        ])

        // Départ du chrono dès la création : l'entrée du logo garde toujours sa durée
        // minimale, même si l'initialisation est instantanée (cache déjà complet).
        startTime = CACurrentMediaTime()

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
        veilLayer.frame = bounds
        glowLayer.frame = CGRect(x: bounds.midX - 240, y: bounds.midY - 360, width: 480, height: 480)
    }

    // MARK: - Présentation

    /// Affiche l'écran de démarrage et renvoie l'instance pour brancher la progression.
    @discardableResult
    static func present(in window: UIWindow, onSkip: (() -> Void)? = nil, completion: (() -> Void)? = nil) -> LaunchSplashView {
        let splash = LaunchSplashView(frame: window.bounds)
        splash.onSkip = onSkip
        splash.onComplete = completion
        window.addSubview(splash)
        window.bringSubviewToFront(splash)
        // Laisse une première image s'afficher avant de lancer les animations.
        DispatchQueue.main.async {
            splash.animate()
        }
        return splash
    }

    // MARK: - Progression réelle

    /// Met à jour la barre et le libellé d'étape (appelé sur le thread principal).
    func setProgress(_ value: Double, stage: String) {
        let clamped = min(max(value, 0), 1)
        progressBar.setProgress(clamped, animated: true)
        if !initFinished {
            stageLabel.text = stage
        }
    }

    /// L'initialisation est terminée : on révèle l'app dès que l'entrée du logo est jouée.
    func completeInitialization() {
        guard !initFinished else { return }
        initFinished = true
        stageLabel.text = L("Prêt")
        progressBar.setProgress(1, animated: true)
        revealIfReady()
    }

    private func skipTapped() {
        guard !initFinished, !didReveal else { return }
        ThemeManager.shared.selectionHaptic()
        initFinished = true
        onSkip?()
        revealIfReady()
    }

    private func animate() {
        if !ThemeManager.shared.animationsEnabled {
            // Réduire les animations : simple fondu court, sans zoom.
            alpha = 0
            UIView.animate(withDuration: 0.22, animations: { self.alpha = 1 }) { _ in
                self.revealIfReady()
            }
            scheduleSkipButton()
            return
        }

        // 1. Le logo jaillit au centre (ressort naturel).
        UIView.animate(withDuration: 0.62, delay: 0.04,
                       usingSpringWithDamping: 0.72, initialSpringVelocity: 0.55,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            self.logoContainer.transform = .identity
            self.logoContainer.alpha = 1
        }

        // 2. Le titre, la signature, la barre et l'étape apparaissent en douceur.
        UIView.animate(withDuration: 0.38, delay: 0.26,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            self.contentStack.arrangedSubviews.dropFirst().forEach {
                if $0 === self.skipButton { return }
                $0.alpha = 1
                $0.transform = .identity
            }
        }

        scheduleSkipButton()
        revealIfReady()
    }

    /// Le bouton « Passer » n'apparaît que si l'initialisation dure un peu.
    private func scheduleSkipButton() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard let self = self, !self.initFinished, !self.didReveal, !self.skipButton.isHidden else { return }
            self.skipButton.isHidden = false
            UIView.animate(withDuration: 0.25, delay: 0, options: [.allowUserInteraction]) {
                self.skipButton.alpha = 1
            }
        }
    }

    private func revealIfReady() {
        guard initFinished, !didReveal else { return }
        let elapsed = CACurrentMediaTime() - startTime
        let minimum: CFTimeInterval = ThemeManager.shared.animationsEnabled ? 1.08 : 0.5
        let delay = max(0, minimum - elapsed) + 0.05
        if delay > 0.01 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.revealNow()
            }
        } else {
            revealNow()
        }
    }

    private func revealNow() {
        guard !didReveal else { return }
        didReveal = true

        guard ThemeManager.shared.animationsEnabled else {
            UIView.animate(withDuration: 0.24, animations: { self.alpha = 0 }) { _ in
                self.finish()
            }
            return
        }

        // Le logo zoome et l'écran se dissout pour révéler l'app.
        UIView.animate(withDuration: 0.46, delay: 0,
                       options: [.curveEaseIn, .allowUserInteraction]) {
            self.logoContainer.transform = CGAffineTransform(scaleX: 2.1, y: 2.1)
            for view in self.contentStack.arrangedSubviews.dropFirst() {
                view.alpha = 0
            }
            self.alpha = 0
        } completion: { _ in
            self.finish()
        }
    }

    private func finish() {
        guard !didFinish else { return }
        didFinish = true
        removeFromSuperview()
        let callback = onComplete
        onComplete = nil
        callback?()
    }
}
