//
//  ThemeManager.swift
//  Purio
//
//  Thème (Auto / Clair / Sombre), couleur d'accent, polices arrondies,
//  haptique et respect de « Réduire les animations ».
//

import UIKit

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
    var cardBorderColor: UIColor { UIColor.separator.withAlphaComponent(0.28) }
    var labelColor: UIColor { .label }
    var secondaryLabelColor: UIColor { .secondaryLabel }
    var accentColor: UIColor { AppSettings.shared.accentChoice.color }
    var accentForegroundColor: UIColor { .white }
    var softAccentColor: UIColor { accentColor.withAlphaComponent(isDark ? 0.24 : 0.13) }
    var destructiveColor: UIColor { .systemRed }
    var successColor: UIColor { .systemGreen }
    var fillColor: UIColor { .tertiarySystemFill }

    // MARK: - Polices

    static func roundedFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return base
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
