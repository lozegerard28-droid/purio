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
    }

    private init() {
        defaults.register(defaults: [
            Keys.accentChoice: AccentChoice.sky.rawValue,
            Keys.hapticsEnabled: true,
            Keys.onboardingDone: false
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
}
