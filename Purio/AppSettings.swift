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

    // MARK: - Keys

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let accentChoice = "purio.accentChoice"
        static let hapticsEnabled = "purio.hapticsEnabled"
        static let onboardingDone = "purio.onboardingDone"
        static let launchCount = "purio.launchCount"
        static let dailyReminderEnabled = "purio.dailyReminderEnabled"
        static let dailyReminderHour = "purio.dailyReminderHour"
        static let dailyReminderMinute = "purio.dailyReminderMinute"
        static let dailyTriageLastDone = "purio.dailyTriageLastDone"
    }

    private init() {
        defaults.register(defaults: [
            Keys.accentChoice: AccentChoice.sky.rawValue,
            Keys.hapticsEnabled: true,
            Keys.onboardingDone: false,
            Keys.dailyReminderEnabled: false,
            Keys.dailyReminderHour: 11,
            Keys.dailyReminderMinute: 0
        ])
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

    // MARK: - Haptique

    var hapticsEnabled: Bool {
        get { defaults.bool(forKey: Keys.hapticsEnabled) }
        set {
            defaults.set(newValue, forKey: Keys.hapticsEnabled)
            if newValue { ThemeManager.shared.selectionHaptic() }
            notifyChanged()
        }
    }

    // MARK: - Onboarding

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: Keys.onboardingDone) }
        set { defaults.set(newValue, forKey: Keys.onboardingDone) }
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
