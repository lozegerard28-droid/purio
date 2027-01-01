//
//  FluidBackgroundView.swift
//  Purio
//
//  Fond animé tricolore : les trois couleurs choisies dans la personnalisation
//  se mélangent lentement comme un fluide (taches douces en dégradé radial).
//  En clair, le trio est adouci en pastel et un voile laiteux clair protège la
//  lisibilité ; en sombre, un voile profond foncé fait ressortir le contenu.
//  Calme, peu gourmand (Core Animation), et fixe si « Réduire les animations ».
//

import UIKit

final class FluidBackgroundView: UIView {

    private let baseLayer = CAGradientLayer()
    private let haloLayer = CAGradientLayer()
    private let veilLayer = CAGradientLayer()
    private var blobLayers: [CAGradientLayer] = []

    private var paletteKey: String = ""
    private var didSetup = false
    private var lastLaidOutSize: CGSize = .zero
    private var themeObservers: [NSObjectProtocol] = []

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        clipsToBounds = true

        baseLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        baseLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(baseLayer)

        for _ in 0..<3 {
            let blob = CAGradientLayer()
            blob.type = .radial
            blob.startPoint = CGPoint(x: 0.5, y: 0.5)
            blob.endPoint = CGPoint(x: 1.0, y: 1.0)
            blobLayers.append(blob)
            layer.addSublayer(blob)
        }

        haloLayer.type = .radial
        haloLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        haloLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(haloLayer)

        // Voile de lisibilité : clair et laiteux en mode clair, profond et
        // sombre en mode sombre. Il adoucit le fluide sans l'effacer.
        veilLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        veilLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        layer.addSublayer(veilLayer)

        // Le fond se rafraîchit dès que le thème ou le trio change.
        let center = NotificationCenter.default
        for name in [Notification.Name.didApplyTheme, Notification.Name.didUpdateAppSettings] {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.applyTheme()
            }
            themeObservers.append(token)
        }
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        themeObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    // MARK: - Palette

    /// Mélange une couleur vers une autre (0 = couleur d'origine, 1 = cible).
    private static func blend(_ color: UIColor, with target: UIColor, amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 1
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 1
        guard color.getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              target.getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else { return color }
        let t = min(max(amount, 0), 1)
        return UIColor(red: r1 + (r2 - r1) * t,
                       green: g1 + (g2 - g1) * t,
                       blue: b1 + (b2 - b1) * t,
                       alpha: a1 + (a2 - a1) * t)
    }

    /// Applique le trio courant, le thème (clair/sombre) et les animations.
    func applyTheme() {
        let theme = ThemeManager.shared
        let rawColors = theme.backgroundColors
        guard rawColors.count == 3 else { return }
        let dark = theme.isDark
        let animate = theme.animationsEnabled
        let key = rawColors.map { $0.hexString }.joined(separator: "-") + (dark ? "-D" : "-L") + (animate ? "-A" : "-S")
        let size = bounds.size
        if didSetup && key == paletteKey && (size.width <= 1 || size == lastLaidOutSize) {
            return
        }
        paletteKey = key
        didSetup = true

        // En clair, le trio est adouci en pastel pour un fond joyeux mais doux.
        // En sombre, les couleurs brutes sont conservées, plus profondes.
        let displayColors: [UIColor] = dark ? rawColors : rawColors.map { Self.blend($0, with: .white, amount: 0.46) }

        // Lavis de base : voile diagonal très doux des trois couleurs.
        baseLayer.colors = [
            displayColors[0].withAlphaComponent(dark ? 0.34 : 0.30).cgColor,
            displayColors[1].withAlphaComponent(dark ? 0.28 : 0.26).cgColor,
            displayColors[2].withAlphaComponent(dark ? 0.32 : 0.28).cgColor
        ]

        // Taches fluides : dégradé radial de chaque couleur vers le transparent.
        let blobAlpha: CGFloat = dark ? 0.52 : 0.40
        for (index, blob) in blobLayers.enumerated() {
            blob.colors = [
                displayColors[index].withAlphaComponent(blobAlpha).cgColor,
                displayColors[index].withAlphaComponent(blobAlpha * 0.45).cgColor,
                displayColors[index].withAlphaComponent(0).cgColor
            ]
            blob.removeAnimation(forKey: "fluidDrift")
        }

        // Halo de brume : lumière blanche très discrète en haut de l'écran.
        haloLayer.colors = [
            UIColor.white.withAlphaComponent(dark ? 0.07 : 0.22).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor
        ]

        // Voile : clair et laiteux en mode clair, sombre et profond en mode sombre.
        if dark {
            veilLayer.colors = [
                UIColor(white: 0.02, alpha: 0.52).cgColor,
                UIColor(white: 0.02, alpha: 0.32).cgColor,
                UIColor(white: 0.02, alpha: 0.56).cgColor
            ]
        } else {
            veilLayer.colors = [
                UIColor.white.withAlphaComponent(0.64).cgColor,
                UIColor.white.withAlphaComponent(0.42).cgColor,
                UIColor.white.withAlphaComponent(0.68).cgColor
            ]
        }

        layoutLayers(size: bounds.size, animate: animate)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size.width > 1, bounds.size.height > 1 else { return }
        if bounds.size != lastLaidOutSize || paletteKey.isEmpty {
            applyTheme()
        }
    }

    // MARK: - Disposition et animation

    private func layoutLayers(size: CGSize, animate: Bool) {
        guard size.width > 1, size.height > 1 else { return }
        lastLaidOutSize = size

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        baseLayer.frame = bounds
        haloLayer.frame = CGRect(x: size.width * 0.5 - size.width * 0.9, y: -size.height * 0.35,
                                 width: size.width * 1.8, height: size.height * 0.85)
        veilLayer.frame = bounds

        let diameter = max(size.width, size.height) * 0.86
        // Trois positions de départ bien réparties (haut-gauche, droite, bas-gauche).
        let anchors: [CGPoint] = [
            CGPoint(x: size.width * 0.12, y: size.height * 0.16),
            CGPoint(x: size.width * 0.92, y: size.height * 0.42),
            CGPoint(x: size.width * 0.32, y: size.height * 0.92)
        ]
        for (index, blob) in blobLayers.enumerated() {
            let center = anchors[index % anchors.count]
            blob.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
            blob.position = center
        }
        CATransaction.commit()

        guard animate, ThemeManager.shared.animationsEnabled else { return }

        // Dérive lente et calme : chaque tache suit une boucle douce en quatre points.
        let paths: [[CGPoint]] = [
            [
                CGPoint(x: size.width * 0.12, y: size.height * 0.16),
                CGPoint(x: size.width * 0.34, y: size.height * 0.10),
                CGPoint(x: size.width * 0.20, y: size.height * 0.38),
                CGPoint(x: size.width * 0.05, y: size.height * 0.30)
            ],
            [
                CGPoint(x: size.width * 0.92, y: size.height * 0.42),
                CGPoint(x: size.width * 0.74, y: size.height * 0.24),
                CGPoint(x: size.width * 0.84, y: size.height * 0.64),
                CGPoint(x: size.width * 1.02, y: size.height * 0.58)
            ],
            [
                CGPoint(x: size.width * 0.32, y: size.height * 0.92),
                CGPoint(x: size.width * 0.14, y: size.height * 0.68),
                CGPoint(x: size.width * 0.56, y: size.height * 0.80),
                CGPoint(x: size.width * 0.42, y: size.height * 1.02)
            ]
        ]
        let durations: [CFTimeInterval] = [26, 34, 40]

        for (index, blob) in blobLayers.enumerated() {
            var values = paths[index % paths.count]
            if let first = values.first { values.append(first) }
            let animation = CAKeyframeAnimation(keyPath: "position")
            animation.values = values.map { NSValue(cgPoint: $0) }
            animation.keyTimes = [0, 0.28, 0.56, 0.8, 1]
            animation.timingFunctions = [
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut)
            ]
            animation.duration = durations[index % durations.count]
            animation.repeatCount = .infinity
            animation.isRemovedOnCompletion = false
            blob.add(animation, forKey: "fluidDrift")
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle ||
              paletteKey.isEmpty else { return }
        applyTheme()
    }
}

/// Ancien nom conservé : tous les écrans utilisent désormais le fond fluide tricolore.
typealias BackgroundGlowView = FluidBackgroundView
