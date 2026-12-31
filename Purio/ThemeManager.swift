//
//  ThemeManager.swift
//  Purio
//
//  Thème (Auto / Clair / Sombre), couleur d'accent, polices arrondies,
//  dégradés de marque, haptique et respect de « Réduire les animations ».
//

import UIKit

extension UIColor {

    /// Variante plus claire ou plus sombre d'une couleur (pour les dégradés et la profondeur).
    func adjusted(by amount: CGFloat) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 1
        guard getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return self
        }
        let newBrightness = min(max(brightness + amount, 0), 1)
        return UIColor(hue: hue, saturation: saturation, brightness: newBrightness, alpha: alpha)
    }

    /// Luminance relative (WCAG 2.x) pour calculer les contrastes.
    var relativeLuminance: CGFloat {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 1
        if !getRed(&r, green: &g, blue: &b, alpha: &a) {
            var w: CGFloat = 0
            guard getWhite(&w, alpha: &a) else { return 0.5 }
            r = w; g = w; b = w
        }
        func linear(_ c: CGFloat) -> CGFloat {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// Rapport de contraste WCAG entre deux couleurs opaques.
    func contrastRatio(with other: UIColor) -> CGFloat {
        let l1 = relativeLuminance
        let l2 = other.relativeLuminance
        let high = max(l1, l2)
        let low = min(l1, l2)
        return (high + 0.05) / (low + 0.05)
    }

    /// Couleur de texte/icône lisible posée sur cette couleur (blanc ou noir selon le contraste).
    var readableForeground: UIColor {
        let dark = UIColor(white: 0.07, alpha: 1)
        let whiteRatio = contrastRatio(with: .white)
        if whiteRatio >= 2.8 { return .white }
        return contrastRatio(with: dark) >= whiteRatio ? dark : .white
    }

    /// Éclaircit ou assombrit la couleur (en gardant la teinte) jusqu'à atteindre
    /// un contraste minimal contre `background`.
    func withContrast(atLeast ratio: CGFloat, against background: UIColor) -> UIColor {
        if contrastRatio(with: background) >= ratio { return self }
        let lighter = background.relativeLuminance < 0.5
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 1
        if getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) {
            var step: CGFloat = 0
            for _ in 0..<50 {
                step += 0.02
                let newBrightness = lighter ? min(brightness + step, 1) : max(brightness - step, 0)
                let candidate = UIColor(hue: hue, saturation: saturation, brightness: newBrightness, alpha: alpha)
                if candidate.contrastRatio(with: background) >= ratio { return candidate }
            }
            return lighter ? UIColor(white: 1, alpha: alpha) : UIColor(white: 0.04, alpha: alpha)
        }
        var white: CGFloat = 0
        if getWhite(&white, alpha: &alpha) {
            var step: CGFloat = 0
            for _ in 0..<50 {
                step += 0.02
                let newWhite = lighter ? min(white + step, 1) : max(white - step, 0)
                let candidate = UIColor(white: newWhite, alpha: alpha)
                if candidate.contrastRatio(with: background) >= ratio { return candidate }
            }
        }
        return readableForeground
    }
}

final class ThemeManager {

    static let shared = ThemeManager()
    private init() {}

    enum Mode: String, CaseIterable {
        case system
        case light
        case dark

        var label: String {
            switch self {
            case .system: return L("Auto")
            case .light: return L("Clair")
            case .dark: return L("Sombre")
            }
        }

        var detail: String {
            switch self {
            case .system: return L("Suit le réglage de l'iPhone")
            case .light: return L("Toujours lumineux")
            case .dark: return L("Toujours sombre")
            }
        }
    }

    private let key = "purio.themeMode"

    var mode: Mode {
        get { Mode(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
            apply()
            NotificationCenter.default.post(name: .didUpdateAppSettings, object: nil)
        }
    }

    var isDark: Bool {
        switch mode {
        case .dark: return true
        case .light: return false
        case .system:
            for scene in UIApplication.shared.connectedScenes {
                guard let windowScene = scene as? UIWindowScene else { continue }
                if let window = windowScene.windows.first(where: { $0.isKeyWindow }) ?? windowScene.windows.first {
                    return window.traitCollection.userInterfaceStyle == .dark
                }
            }
            return UITraitCollection.current.userInterfaceStyle == .dark
        }
    }

    // MARK: - Couleurs

    var backgroundColor: UIColor { .systemGroupedBackground }
    var cardColor: UIColor { .secondarySystemGroupedBackground }
    var elevatedCardColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1)
                : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1)
        }
    }
    var cardBorderColor: UIColor { UIColor.separator.withAlphaComponent(0.22) }
    var labelColor: UIColor { .label }
    var secondaryLabelColor: UIColor { .secondaryLabel }
    /// Couleur de remplissage brute choisie par l'utilisateur (boutons pleins, pastilles).
    var accentFillColor: UIColor { AppSettings.shared.accentChoice.color }

    /// Couleur d'accent lisible pour les textes, icônes et teintes, adaptée au thème
    /// courant (assombrie en mode clair, éclaircie en mode sombre si besoin).
    var accentColor: UIColor {
        let surface: UIColor = isDark
            ? UIColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1)
            : UIColor(red: 0.99, green: 0.99, blue: 1.0, alpha: 1)
        return accentFillColor.withContrast(atLeast: 4.2, against: surface)
    }

    /// Variante claire / profonde de la couleur de remplissage (dégradés).
    var accentLightColor: UIColor { accentFillColor.adjusted(by: isDark ? 0.10 : 0.08) }
    var accentDeepColor: UIColor { accentFillColor.adjusted(by: isDark ? -0.12 : -0.16) }

    /// Couleur de premier plan (texte, icône) parfaitement lisible sur un remplissage d'accent.
    var accentForegroundColor: UIColor { foreground(on: accentFillColor) }

    /// Couleur de premier plan lisible sur une couleur donnée.
    func foreground(on color: UIColor) -> UIColor {
        color.readableForeground
    }

    /// Fond teinté très doux pour les boutons secondaires et pastilles.
    var softAccentColor: UIColor { accentFillColor.withAlphaComponent(isDark ? 0.26 : 0.13) }
    var destructiveColor: UIColor { .systemRed }
    var successColor: UIColor { .systemGreen }
    var fillColor: UIColor { .tertiarySystemFill }

    /// Dégradé de la couleur d'accent (clair → profond).
    var accentGradientColors: [CGColor] {
        [accentLightColor.cgColor, accentFillColor.cgColor, accentDeepColor.cgColor]
    }

    /// Dégradé descendant classique pour les boutons et pastilles.
    var accentGradientPair: [CGColor] {
        [accentLightColor.cgColor, accentFillColor.cgColor]
    }

    var brandGradientPair: [CGColor] {
        [
            UIColor(red: 0.36, green: 0.76, blue: 1.00, alpha: 1).cgColor,
            UIColor(red: 0.10, green: 0.55, blue: 0.98, alpha: 1).cgColor
        ]
    }

    var shadowColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 0, alpha: 0.55)
                : UIColor(red: 0.05, green: 0.16, blue: 0.30, alpha: 0.16)
        }
    }

    // MARK: - Polices

    static func roundedFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return base
    }

    /// Police arrondie qui suit Dynamic Type.
    static func roundedScaledFont(size: CGFloat, weight: UIFont.Weight, textStyle: UIFont.TextStyle = .body) -> UIFont {
        let font = roundedFont(size: size, weight: weight)
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: font)
    }

    var animationsEnabled: Bool {
        !UIAccessibility.isReduceMotionEnabled
    }

    // MARK: - Application

    func apply() {
        let style: UIUserInterfaceStyle
        switch mode {
        case .dark: style = .dark
        case .light: style = .light
        case .system: style = .unspecified
        }
        let tint = accentColor
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
                window.tintColor = tint
            }
        }
    }

    // MARK: - Haptique

    func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard AppSettings.shared.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    func notificationHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard AppSettings.shared.hapticsEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }

    func selectionHaptic() {
        guard AppSettings.shared.hapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
