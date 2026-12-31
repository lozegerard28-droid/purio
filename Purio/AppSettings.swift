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
        case orange
        case coral
        case purple
        case emerald

        var label: String {
            switch self {
            case .sky: return L("Bleu ciel")
            case .blue: return L("Bleu iOS")
            case .orange: return L("Orange")
            case .coral: return L("Rouge corail")
            case .purple: return L("Violet")
            case .emerald: return L("Émeraude")
            }
        }

        var color: UIColor {
            switch self {
            case .sky: return UIColor(red: 0.16, green: 0.62, blue: 0.98, alpha: 1.0)
            case .blue: return .systemBlue
            case .orange: return .systemOrange
            case .coral: return .systemPink
            case .purple: return .systemIndigo
            case .emerald: return .systemGreen
            }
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
