//
//  FluidBackgroundView.swift
//  Purio
//
//  Fond animé tricolore : les trois couleurs choisies dans la personnalisation
//  se mélangent lentement comme un fluide (taches douces en dégradé radial),
//  derrière un halo de brume légère qui garde l'interface parfaitement lisible.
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
    private var themeObserver: NSObjectProtocol?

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
        haloLayer.colors = [
            UIColor.white.withAlphaComponent(0.20).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor
        ]
        layer.addSublayer(haloLayer)

        veilLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        veilLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        layer.addSublayer(veilLayer)

        // Le fond se rafraîchit dès que le thème ou le trio change.
        themeObserver = NotificationCenter.default.addObserver(forName: .didApplyTheme, object: nil, queue: .main) { [weak self] _ in
            self?.applyTheme()
        }
        applyTheme()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let observer = themeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Palette

    /// Applique le trio courant, le thème (clair/sombre) et les animations.
    func applyTheme() {
        let theme = ThemeManager.shared
        let colors = theme.fluidColors
        guard colors.count == 3 else { return }
        let dark = theme.isDark
        let animate = theme.animationsEnabled
        let key = colors.map { $0.hexString }.joined(separator: "-") + (dark ? "-D" : "-L") + (animate ? "-A" : "-S")
        let size = bounds.size
        if didSetup && key == paletteKey && size.width > 1, size == lastLaidOutSize {
            return
        }
        paletteKey = key
        didSetup = true

        let surface = theme.backgroundColor.resolvedColor(with: traitCollection)

        // Voile de base : lavis diagonal très doux des trois couleurs.
        baseLayer.colors = [
            colors[0].withAlphaComponent(dark ? 0.30 : 0.22).cgColor,
            colors[1].withAlphaComponent(dark ? 0.24 : 0.18).cgColor,
            colors[2].withAlphaComponent(dark ? 0.28 : 0.20).cgColor
        ]

        // Taches fluides : dégradé radial de chaque couleur vers le transparent.
        let blobAlpha: CGFloat = dark ? 0.55 : 0.42
        for (index, blob) in blobLayers.enumerated() {
            blob.colors = [
                colors[index].withAlphaComponent(blobAlpha).cgColor,
                colors[index].withAlphaComponent(blobAlpha * 0.45).cgColor,
                colors[index].withAlphaComponent(0).cgColor
            ]
            blob.removeAnimation(forKey: "fluidDrift")
        }

        // Halo de brume : lumière blanche très discrète en haut de l'écran.
        haloLayer.colors = [
            UIColor.white.withAlphaComponent(dark ? 0.10 : 0.30).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor
        ]

        // Voile de brume : dégradé du fond système, plus dense en haut et en bas
        // pour que les textes et les cartes restent toujours bien lisibles.
        veilLayer.colors = [
            surface.withAlphaComponent(dark ? 0.42 : 0.52).cgColor,
            surface.withAlphaComponent(dark ? 0.10 : 0.10).cgColor,
            surface.withAlphaComponent(dark ? 0.46 : 0.54).cgColor
        ]

        layoutLayers(size: bounds.size, animate: animate)
    }

    private var lastLaidOutSize: CGSize = .zero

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
