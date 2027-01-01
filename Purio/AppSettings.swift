//
//  AppSettings.swift
//  Purio
//
//  Préférences de l'app : couleur d'accent, haptique, langue, onboarding.
//

import UIKit

extension Notification.Name {
    static let didUpdateAppSettings = Notification.Name("purio.didUpdateAppSettings")
    static let didChangeLanguage = Notification.Name("purio.didChangeLanguage")
    static let libraryDidChange = Notification.Name("purio.libraryDidChange")
    static let libraryStoreDidChange = Notification.Name("purio.libraryStoreDidChange")
    static let openDeleteListRequested = Notification.Name("purio.openDeleteListRequested")
    static let dailyTriageDidChange = Notification.Name("purio.dailyTriageDidChange")
}

final class AppSettings {

    static let shared = AppSettings()

    // MARK: - Couleur d'accent

    enum AccentChoice: String, CaseIterable {
        case sky
        case blue
        case cyan
        case teal
        case mint
        case green
        case emerald
        case lime
        case yellow
        case amber
        case orange
        case coral
        case red
        case pink
        case magenta
        case purple
        case indigo
        case brown
        case slate

        var label: String {
            switch self {
            case .sky: return L("Bleu ciel")
            case .blue: return L("Bleu iOS")
            case .cyan: return L("Cyan")
            case .teal: return L("Turquoise")
            case .mint: return L("Menthe")
            case .green: return L("Vert")
            case .emerald: return L("Émeraude")
            case .lime: return L("Lime")
            case .yellow: return L("Jaune")
            case .amber: return L("Ambre")
            case .orange: return L("Orange")
            case .coral: return L("Rouge corail")
            case .red: return L("Rouge")
            case .pink: return L("Rose")
            case .magenta: return L("Magenta")
            case .purple: return L("Violet")
            case .indigo: return L("Indigo")
            case .brown: return L("Brun")
            case .slate: return L("Ardoise")
            }
        }

        /// Couleur de remplissage (boutons pleins, pastilles, dégradés).
        var color: UIColor {
            switch self {
            case .sky: return Self.rgb(41, 158, 251)
            case .blue: return Self.rgb(0, 122, 255)
            case .cyan: return Self.rgb(50, 173, 230)
            case .teal: return Self.rgb(0, 150, 160)
            case .mint: return Self.rgb(0, 199, 190)
            case .green: return Self.rgb(52, 199, 89)
            case .emerald: return Self.rgb(16, 185, 129)
            case .lime: return Self.rgb(171, 224, 31)
            case .yellow: return Self.rgb(255, 214, 10)
            case .amber: return Self.rgb(255, 179, 0)
            case .orange: return Self.rgb(255, 149, 0)
            case .coral: return Self.rgb(255, 107, 94)
            case .red: return Self.rgb(255, 59, 48)
            case .pink: return Self.rgb(255, 45, 85)
            case .magenta: return Self.rgb(214, 51, 166)
            case .purple: return Self.rgb(175, 82, 222)
            case .indigo: return Self.rgb(88, 86, 214)
            case .brown: return Self.rgb(162, 132, 94)
            case .slate: return Self.rgb(100, 116, 139)
            }
        }

        /// Couleur de premier plan lisible posée sur cette couleur (blanc ou sombre).
        var foregroundColor: UIColor { color.readableForeground }

        private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor {
            UIColor(red: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: 1.0)
        }
    }

    // MARK: - Trio fluide (fond animé + dégradés d'accent)

    /// Palette préréglée de trois couleurs pour le fond fluide.
    struct FluidPreset {
        let id: String
        let colors: [UIColor]

        var name: String {
            switch id {
            case "aurore": return L("Aurore")
            case "lagune": return L("Lagune")
            case "coucher": return L("Coucher de soleil")
            case "printemps": return L("Printemps")
            case "bonbon": return L("Bonbon")
            case "nuit": return L("Nuit")
            default: return L("Personnalisé")
            }
        }
    }

    /// Palettes préréglées. La première (« Aurore ») est le trio par défaut :
    /// bleu ciel, turquoise et abricot, joyeux et lisible en clair comme en sombre.
    static let fluidPresets: [FluidPreset] = [
        FluidPreset(id: "aurore", colors: [
            UIColor(hex: "#3FA9FF") ?? .systemBlue,
            UIColor(hex: "#35D6C4") ?? .systemTeal,
            UIColor(hex: "#FFB35C") ?? .systemOrange
        ]),
        FluidPreset(id: "lagune", colors: [
            UIColor(hex: "#2F7DFF") ?? .systemBlue,
            UIColor(hex: "#19C3E6") ?? .systemCyan,
            UIColor(hex: "#33DFA8") ?? .systemMint
        ]),
        FluidPreset(id: "coucher", colors: [
            UIColor(hex: "#FF8A5B") ?? .systemOrange,
            UIColor(hex: "#FF5E9C") ?? .systemPink,
            UIColor(hex: "#9C6BFF") ?? .systemPurple
        ]),
        FluidPreset(id: "printemps", colors: [
            UIColor(hex: "#4FD36B") ?? .systemGreen,
            UIColor(hex: "#C6E84B") ?? .systemYellow,
            UIColor(hex: "#FFD24A") ?? .systemYellow
        ]),
        FluidPreset(id: "bonbon", colors: [
            UIColor(hex: "#FF7AC8") ?? .systemPink,
            UIColor(hex: "#C68BFF") ?? .systemPurple,
            UIColor(hex: "#6BA8FF") ?? .systemBlue
        ]),
        FluidPreset(id: "nuit", colors: [
            UIColor(hex: "#5B6CFF") ?? .systemIndigo,
            UIColor(hex: "#A05BFF") ?? .systemPurple,
            UIColor(hex: "#00C2D1") ?? .systemTeal
        ])
    ]

    static var defaultFluidColors: [UIColor] {
        fluidPresets.first?.colors ?? [.systemBlue, .systemTeal, .systemOrange]
    }

    // MARK: - Keys

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let accentChoice = "purio.accentChoice"
        static let fluidColors = "purio.fluidColors"
        static let fluidSolidMode = "purio.fluidSolidMode"
        static let customButtonAccentEnabled = "purio.customButtonAccentEnabled"
        static let buttonAccentColor = "purio.buttonAccentColor"
        static let buttonOpacity = "purio.buttonOpacity"
        static let hapticsEnabled = "purio.hapticsEnabled"
        static let onboardingDone = "purio.onboardingDone"
        static let tutorialSeen = "purio.tutorialSeen"
        static let launchCount = "purio.launchCount"
        static let dailyReminderEnabled = "purio.dailyReminderEnabled"
        static let dailyReminderHour = "purio.dailyReminderHour"
        static let dailyReminderMinute = "purio.dailyReminderMinute"
        static let dailyTriageLastDone = "purio.dailyTriageLastDone"
    }

    private init() {
        defaults.register(defaults: [
            Keys.accentChoice: AccentChoice.sky.rawValue,
            Keys.fluidColors: AppSettings.defaultFluidColors.map { $0.hexString },
            Keys.fluidSolidMode: false,
            Keys.customButtonAccentEnabled: false,
            Keys.buttonOpacity: 1.0,
            Keys.hapticsEnabled: true,
            Keys.onboardingDone: false,
            Keys.dailyReminderEnabled: false,
            Keys.dailyReminderHour: 11,
            Keys.dailyReminderMinute: 0
        ])
        // V1.7.0 : les utilisateurs déjà passés par l'accueil ne revoient pas
        // le tutoriel après une mise à jour. Seule une première installation
        // (onboarding pas encore terminé) le verra.
        if defaults.object(forKey: Keys.tutorialSeen) == nil && defaults.bool(forKey: Keys.onboardingDone) {
            defaults.set(true, forKey: Keys.tutorialSeen)
        }
    }

    private func notifyChanged() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .didUpdateAppSettings, object: nil)
        }
    }

    // MARK: - Accent

    var accentChoice: AccentChoice {
        get { AccentChoice(rawValue: defaults.string(forKey: Keys.accentChoice) ?? "") ?? .sky }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.accentChoice)
            notifyChanged()
        }
    }

    // MARK: - Trio fluide

    /// Les trois couleurs du fond fluide. Si l'utilisateur n'en a jamais choisi,
    /// on décline l'ancienne couleur d'accent (migration 1.2.0) en trio harmonieux.
    var fluidColors: [UIColor] {
        get {
            if let stored = defaults.stringArray(forKey: Keys.fluidColors), stored.count == 3 {
                var colors: [UIColor] = []
                for hex in stored {
                    if let color = UIColor(hex: hex) {
                        colors.append(color)
                    }
                }
                if colors.count == 3 { return colors }
            }
            return legacyFluidColors()
        }
        set {
            guard newValue.count == 3 else { return }
            defaults.set(newValue.map { $0.hexString }, forKey: Keys.fluidColors)
            notifyChanged()
        }
    }

    /// Ancienne couleur d'accent (1.2.0) déclinée en trio si aucun trio n'est encore stocké.
    private func legacyFluidColors() -> [UIColor] {
        let choice = accentChoice
        if choice == .sky { return AppSettings.defaultFluidColors }
        let base = choice.color
        return [
            base,
            base.hueShifted(by: 0.07).adjusted(by: 0.06),
            base.hueShifted(by: -0.08).adjusted(by: -0.04)
        ]
    }

    /// Applique une palette préréglée.
    func applyFluidPreset(_ preset: FluidPreset) {
        fluidColors = preset.colors
    }

    /// Palette préréglée correspondant exactement au trio courant, sinon nil.
    var matchingFluidPreset: FluidPreset? {
        let current = fluidColors.map { $0.hexString.uppercased() }
        return AppSettings.fluidPresets.first { preset in
            preset.colors.map { $0.hexString.uppercased() } == current
        }
    }

    /// Résumé lisible du fond (nom de la palette, « Couleur unique » ou « Personnalisé »).
    var fluidSummary: String {
        if fluidSolidMode { return L("Couleur unique") }
        return matchingFluidPreset?.name ?? L("Personnalisé")
    }

    /// Remet le trio par défaut (et quitte le mode couleur unique).
    func resetFluidColors() {
        defaults.set(AppSettings.defaultFluidColors.map { $0.hexString }, forKey: Keys.fluidColors)
        defaults.set(false, forKey: Keys.fluidSolidMode)
        notifyChanged()
    }

    // MARK: - Apparence avancée (V1.7.0)

    /// Fond en couleur unique (une seule couleur) au lieu du dégradé de trois couleurs.
    var fluidSolidMode: Bool {
        get { defaults.bool(forKey: Keys.fluidSolidMode) }
        set {
            defaults.set(newValue, forKey: Keys.fluidSolidMode)
            notifyChanged()
        }
    }

    /// Utiliser une couleur d'accent distincte pour les boutons et accents,
    /// séparée des couleurs du fond.
    var customButtonAccentEnabled: Bool {
        get { defaults.bool(forKey: Keys.customButtonAccentEnabled) }
        set {
            defaults.set(newValue, forKey: Keys.customButtonAccentEnabled)
            notifyChanged()
        }
    }

    /// Couleur d'accent choisie pour les boutons quand elle est distincte du fond.
    var buttonAccentColor: UIColor {
        get {
            if let hex = defaults.string(forKey: Keys.buttonAccentColor), let color = UIColor(hex: hex) {
                return color
            }
            return fluidColors.first ?? AppSettings.defaultFluidColors.first ?? .systemBlue
        }
        set {
            defaults.set(newValue.hexString, forKey: Keys.buttonAccentColor)
            notifyChanged()
        }
    }

    /// Opacité de la couleur des boutons (0,30 à 1,00).
    var buttonOpacity: CGFloat {
        get {
            let raw = defaults.object(forKey: Keys.buttonOpacity) == nil ? 1.0 : defaults.double(forKey: Keys.buttonOpacity)
            return CGFloat(min(max(raw, 0.30), 1.0))
        }
        set {
            let clamped = min(max(Double(newValue), 0.30), 1.0)
            defaults.set(clamped, forKey: Keys.buttonOpacity)
            notifyChanged()
        }
    }

    /// Remet toute l'apparence par défaut (fond, boutons, opacité).
    func resetAppearance() {
        defaults.set(AppSettings.defaultFluidColors.map { $0.hexString }, forKey: Keys.fluidColors)
        defaults.set(false, forKey: Keys.fluidSolidMode)
        defaults.set(false, forKey: Keys.customButtonAccentEnabled)
        defaults.removeObject(forKey: Keys.buttonAccentColor)
        defaults.set(1.0, forKey: Keys.buttonOpacity)
        notifyChanged()
    }

    // MARK: - Haptique

    var hapticsEnabled: Bool {
        get { defaults.bool(forKey: Keys.hapticsEnabled) }
        set {
            defaults.set(newValue, forKey: Keys.hapticsEnabled)
            if newValue { ThemeManager.shared.selectionHaptic() }
            notifyChanged()
        }
    }

    // MARK: - Onboarding et tutoriel

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Keys.onboardingDone) }
        set { defaults.set(newValue, forKey: Keys.onboardingDone) }
    }

    /// Le tutoriel de première installation a-t-il été terminé (ou passé) ?
    var hasSeenTutorial: Bool {
        get { defaults.bool(forKey: Keys.tutorialSeen) }
        set { defaults.set(newValue, forKey: Keys.tutorialSeen) }
    }

    // MARK: - Rappel quotidien et tri du jour

    /// Rappel quotidien activé (notification locale à l'heure choisie, 11:00 par défaut).
    var dailyReminderEnabled: Bool {
        get { defaults.bool(forKey: Keys.dailyReminderEnabled) }
        set {
            defaults.set(newValue, forKey: Keys.dailyReminderEnabled)
            notifyChanged()
        }
    }

    /// Heure du rappel (0 à 23).
    var dailyReminderHour: Int {
        get {
            if defaults.object(forKey: Keys.dailyReminderHour) == nil { return 11 }
            return min(max(defaults.integer(forKey: Keys.dailyReminderHour), 0), 23)
        }
        set {
            defaults.set(min(max(newValue, 0), 23), forKey: Keys.dailyReminderHour)
            notifyChanged()
        }
    }

    /// Minute du rappel (0 à 59).
    var dailyReminderMinute: Int {
        get { min(max(defaults.integer(forKey: Keys.dailyReminderMinute), 0), 59) }
        set {
            defaults.set(min(max(newValue, 0), 59), forKey: Keys.dailyReminderMinute)
            notifyChanged()
        }
    }

    /// Heure du rappel formatée selon la locale (par exemple « 11:00 »).
    var dailyReminderTimeText: String {
        var comps = DateComponents()
        comps.hour = dailyReminderHour
        comps.minute = dailyReminderMinute
        let date = Calendar.current.date(from: comps) ?? Date()
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// Clé du jour courant (année-mois-jour, calendrier local).
    var todayKey: String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    /// Le tri du jour (même jour, années précédentes) a-t-il été fait aujourd'hui ?
    var hasTriagedToday: Bool {
        defaults.string(forKey: Keys.dailyTriageLastDone) == todayKey
    }

    /// Marque le tri du jour comme fait pour aujourd'hui.
    func markTriagedToday() {
        defaults.set(todayKey, forKey: Keys.dailyTriageLastDone)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .dailyTriageDidChange, object: nil)
        }
    }

    /// Réinitialise l'état du tri du jour (utilisé par « Réinitialiser les choix »).
    func resetDailyTriageState() {
        defaults.removeObject(forKey: Keys.dailyTriageLastDone)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .dailyTriageDidChange, object: nil)
        }
    }
}
