//
//  ThemeManager.swift
//  Purio
//
//  Thème (Auto / Clair / Sombre), couleur d'accent, polices arrondies,
//  dégradés de marque, haptique et respect de « Réduire les animations ».
//

import UIKit

extension Notification.Name {
    /// Émis quand le thème ou le trio fluide est appliqué (fond animé à rafraîchir).
    static let didApplyTheme = Notification.Name("purio.didApplyTheme")
}

extension UIColor {

    /// Décale la teinte de la couleur (delta en fraction de tour, 0.1 = 36°).
    func hueShifted(by delta: CGFloat) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 1
        guard getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
            return self
        }
        var newHue = (hue + delta).truncatingRemainder(dividingBy: 1)
        if newHue < 0 { newHue += 1 }
        return UIColor(hue: newHue, saturation: saturation, brightness: brightness, alpha: alpha)
    }

    /// Mélange deux couleurs (fraction 0 = cette couleur, 1 = l'autre).
    func blended(with other: UIColor, fraction: CGFloat) -> UIColor {
        let f = min(max(fraction, 0), 1)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        guard getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else { return self }
        return UIColor(red: r1 + (r2 - r1) * f, green: g1 + (g2 - g1) * f,
                       blue: b1 + (b2 - b1) * f, alpha: a1 + (a2 - a1) * f)
    }

    /// Moyenne simple d'une liste de couleurs (pour choisir un texte lisible sur un dégradé).
    static func average(of colors: [UIColor]) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        var count: CGFloat = 0
        for color in colors {
            var cr: CGFloat = 0, cg: CGFloat = 0, cb: CGFloat = 0, ca: CGFloat = 1
            if color.getRed(&cr, green: &cg, blue: &cb, alpha: &ca) {
                r += cr; g += cg; b += cb; a += ca; count += 1
            }
        }
        guard count > 0 else { return .systemBlue }
        return UIColor(red: r / count, green: g / count, blue: b / count, alpha: a / count)
    }

    /// Chaîne hexadécimale « #RRGGBB » (couleurs concrètes uniquement).
    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        if !getRed(&r, green: &g, blue: &b, alpha: &a) {
            var white: CGFloat = 0
            if getWhite(&white, alpha: &a) { r = white; g = white; b = white }
        }
        return String(format: "#%02X%02X%02X", Int((min(max(r, 0), 1) * 255).rounded()),
                      Int((min(max(g, 0), 1) * 255).rounded()), Int((min(max(b, 0), 1) * 255).rounded()))
    }

    /// Couleur depuis une chaîne « #RRGGBB ».
    convenience init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255.0,
                  green: CGFloat((value >> 8) & 0xFF) / 255.0,
                  blue: CGFloat(value & 0xFF) / 255.0, alpha: 1.0)
    }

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
        // Toujours la couleur (blanc ou encre foncée) qui donne le meilleur contraste réel.
        let dark = UIColor(white: 0.07, alpha: 1)
        return contrastRatio(with: dark) >= contrastRatio(with: .white) ? dark : .white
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

    /// Fond de fenêtre (sous le fond fluide) : clair et net en mode clair, profond en sombre.
    var backgroundColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.05, green: 0.05, blue: 0.08, alpha: 1)
                : UIColor(red: 0.965, green: 0.965, blue: 0.985, alpha: 1)
        }
    }

    /// Surface de carte posée sur le fond fluide : blanche laiteuse en clair,
    /// ardoise translucide en sombre (verre liquide discret).
    var cardColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 0.90)
                : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.86)
        }
    }

    var elevatedCardColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 0.96)
                : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.94)
        }
    }

    /// Bordure fine et lisible des cartes dans les deux thèmes.
    var cardBorderColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 1.0, alpha: 0.09)
                : UIColor(red: 0.09, green: 0.16, blue: 0.30, alpha: 0.10)
        }
    }

    /// Piste des contrôles segmentés et des barres de progression.
    var trackColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 1.0, alpha: 0.13)
                : UIColor(red: 0.09, green: 0.16, blue: 0.30, alpha: 0.08)
        }
    }

    var labelColor: UIColor { .label }
    var secondaryLabelColor: UIColor { .secondaryLabel }

    // MARK: Trio fluide (fond animé + dégradés d'accent fixes)

    /// Les trois couleurs choisies pour le fond (persistées).
    var fluidColors: [UIColor] { AppSettings.shared.fluidColors }

    /// Palette réellement utilisée par le fond fluide : les trois couleurs,
    /// ou la couleur unique répétée trois fois (V1.7.0).
    var backgroundColors: [UIColor] {
        let raw = fluidColors
        if AppSettings.shared.fluidSolidMode {
            let single = raw.first ?? .systemBlue
            return [single, single, single]
        }
        return raw.count == 3 ? raw : AppSettings.defaultFluidColors
    }

    /// Palette des boutons et accents : celle du fond, ou la couleur distincte
    /// choisie dans Apparence (V1.7.0).
    var buttonColors: [UIColor] {
        if AppSettings.shared.customButtonAccentEnabled {
            let single = AppSettings.shared.buttonAccentColor
            return [single, single, single]
        }
        return backgroundColors
    }

    /// Les trois couleurs d'accent en CGColor (pastilles, logo, cartes d'accent).
    var fluidGradientColors: [CGColor] { buttonColors.map { $0.cgColor } }

    /// Couleur moyenne du trio d'accent (fonds teintés, ombres, contraste).
    var accentAverageColor: UIColor { UIColor.average(of: buttonColors) }

    /// Couleur de remplissage brute de référence (première couleur d'accent).
    var accentFillColor: UIColor { buttonColors.first ?? .systemBlue }

    /// Couleur d'accent lisible pour les textes, icônes et teintes, adaptée au thème
    /// courant : la couleur d'accent qui contraste le mieux, ajustée si besoin.
    var accentColor: UIColor {
        let surface: UIColor = isDark
            ? UIColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1)
            : UIColor(red: 0.99, green: 0.99, blue: 1.0, alpha: 1)
        let colors = buttonColors
        var best = accentFillColor
        var bestRatio = best.contrastRatio(with: surface)
        for color in colors.dropFirst() {
            let ratio = color.contrastRatio(with: surface)
            if ratio > bestRatio {
                best = color
                bestRatio = ratio
            }
        }
        return best.withContrast(atLeast: 4.2, against: surface)
    }

    /// Cette couleur correspond-elle à l'accent (pour appliquer le dégradé d'accent) ?
    func isAccentTint(_ color: UIColor) -> Bool {
        color == accentColor || color == accentFillColor || color == accentAverageColor
    }

    /// Variante claire / profonde de la couleur de remplissage (éléments ponctuels).
    var accentLightColor: UIColor { accentFillColor.adjusted(by: isDark ? 0.10 : 0.08) }
    var accentDeepColor: UIColor { (buttonColors.last ?? accentFillColor).adjusted(by: isDark ? -0.12 : -0.16) }

    /// Couleur de premier plan (texte, icône) lisible sur TOUTES les couleurs du
    /// dégradé d'accent : blanc ou encre foncée selon le contraste réel le plus faible.
    var accentForegroundColor: UIColor {
        let colors = buttonColors
        guard !colors.isEmpty else { return .white }
        let ink = UIColor(white: 0.06, alpha: 1)
        let white = UIColor.white
        let minWhite = colors.map { $0.contrastRatio(with: white) }.min() ?? 1
        let minInk = colors.map { $0.contrastRatio(with: ink) }.min() ?? 1
        return minWhite >= minInk ? white : ink
    }

    /// Couleur de premier plan lisible sur les boutons, en tenant compte de
    /// l'opacité choisie pour la couleur des boutons (V1.7.0).
    var buttonForegroundColor: UIColor {
        let alpha = CGFloat(AppSettings.shared.buttonOpacity)
        let raw = buttonColors
        guard !raw.isEmpty else { return .white }
        let backdrop: UIColor = isDark
            ? UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1)
            : UIColor.white
        let effective: [UIColor] = alpha >= 0.999 ? raw : raw.map {
            $0.withAlphaComponent(1).blended(with: backdrop, fraction: 1 - alpha)
        }
        let ink = UIColor(white: 0.06, alpha: 1)
        let white = UIColor.white
        let minWhite = effective.map { $0.contrastRatio(with: white) }.min() ?? 1
        let minInk = effective.map { $0.contrastRatio(with: ink) }.min() ?? 1
        return minWhite >= minInk ? white : ink
    }

    /// Couleur de premier plan lisible sur une couleur donnée.
    func foreground(on color: UIColor) -> UIColor {
        color.readableForeground
    }

    /// Fond teinté très doux pour les boutons secondaires et pastilles.
    var softAccentColor: UIColor { accentAverageColor.withAlphaComponent(isDark ? 0.26 : 0.13) }
    var destructiveColor: UIColor { .systemRed }
    var successColor: UIColor { .systemGreen }
    var fillColor: UIColor { trackColor }

    /// Dégradé d'accent fixe (sans transparence) pour les cartes et pastilles.
    var accentGradientColors: [CGColor] { fluidGradientColors }

    /// Dégradé des boutons, avec l'opacité choisie dans Apparence (V1.7.0).
    var accentGradientPair: [CGColor] {
        let alpha = CGFloat(AppSettings.shared.buttonOpacity)
        return buttonColors.map { $0.withAlphaComponent(alpha).cgColor }
    }

    var brandGradientPair: [CGColor] { fluidGradientColors }

    var shadowColor: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 0, alpha: 0.52)
                : UIColor(red: 0.06, green: 0.15, blue: 0.28, alpha: 0.13)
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
        // Langues de droite à gauche (arabe, hébreu) : toute la mise en page est inversée.
        let language = Localizer.shared.language
        let isRTL = language == .arabic || language == .hebrew
        let semantic: UISemanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                // Ne réécrire le style que s'il change vraiment : le réécrire à
                // chaque geste du sélecteur de couleur provoquait un écran blanc
                // et un blocage de l'app (V1.7.0).
                if window.overrideUserInterfaceStyle != style {
                    window.overrideUserInterfaceStyle = style
                }
                if window.tintColor != tint {
                    window.tintColor = tint
                }
                if window.semanticContentAttribute != semantic {
                    window.semanticContentAttribute = semantic
                }
                window.backgroundColor = backgroundColor
            }
        }
        NotificationCenter.default.post(name: .didApplyTheme, object: nil)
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
