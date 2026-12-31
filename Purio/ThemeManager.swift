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

    /// Couleur lisible pour un texte ou une icône posés sur cette couleur.
    var readableForeground: UIColor {
        var white: CGFloat = 0
        var alpha: CGFloat = 1
        if getWhite(&white, alpha: &alpha) {
            return white > 0.62 ? UIColor(white: 0.09, alpha: 1) : .white
        }
        return .white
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
    var accentColor: UIColor { AppSettings.shared.accentChoice.color }
    var accentLightColor: UIColor { accentColor.adjusted(by: isDark ? 0.12 : 0.10) }
    var accentDeepColor: UIColor { accentColor.adjusted(by: isDark ? -0.10 : -0.14) }
    var accentForegroundColor: UIColor { .white }
    var softAccentColor: UIColor { accentColor.withAlphaComponent(isDark ? 0.26 : 0.13) }
    var destructiveColor: UIColor { .systemRed }
    var successColor: UIColor { .systemGreen }
    var fillColor: UIColor { .tertiarySystemFill }

    /// Dégradé de la couleur d'accent (clair → profond).
    var accentGradientColors: [CGColor] {
        [accentLightColor.cgColor, accentColor.cgColor, accentDeepColor.cgColor]
    }

    /// Dégradé descendant classique pour les boutons et pastilles.
    var accentGradientPair: [CGColor] {
        [accentLightColor.cgColor, accentColor.cgColor]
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
        let accent = accentColor
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
                window.tintColor = accent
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
