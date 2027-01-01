//
//  DailyReminderManager.swift
//  Purio
//
//  Rappel quotidien (notification locale à l'heure choisie, 11:00 par défaut)
//  et aide au tri du jour : les photos du jour et du mois actuels prises lors
//  des années précédentes. Tout reste sur l'iPhone.
//

import Foundation
import UserNotifications
import UIKit

extension Notification.Name {
    /// Émis quand l'utilisateur touche la notification de rappel quotidien.
    static let openDailyTriageRequested = Notification.Name("purio.openDailyTriageRequested")
}

final class DailyReminderManager {

    static let shared = DailyReminderManager()

    /// Identifiant de la notification quotidienne (remplacée à chaque mise à jour).
    private let reminderIdentifier = "purio.daily.triage"
    private let center = UNUserNotificationCenter.current()

    private init() {}

    // MARK: - Autorisation

    /// Demande l'autorisation de notification si elle n'a jamais été demandée.
    /// `completion` reçoit true si les notifications sont autorisées.
    func requestAuthorizationIfNeeded(completion: @escaping (Bool) -> Void) {
        center.getNotificationSettings { [weak self] settings in
            guard let self = self else { return }
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async { completion(true) }
            case .notDetermined:
                self.center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    DispatchQueue.main.async { completion(granted) }
                }
            default:
                DispatchQueue.main.async { completion(false) }
            }
        }
    }

    /// État courant de l'autorisation (pour l'affichage dans les Réglages).
    func refreshAuthorization(completion: @escaping (Bool) -> Void) {
        center.getNotificationSettings { settings in
            let ok: Bool
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: ok = true
            default: ok = false
            }
            DispatchQueue.main.async { completion(ok) }
        }
    }

    // MARK: - Programmation

    /// (Re)programme la notification quotidienne selon les réglages actuels.
    func syncSchedule() {
        center.removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])
        let settings = AppSettings.shared
        guard settings.dailyReminderEnabled else { return }

        let content = UNMutableNotificationContent()
        content.title = L("Tri du jour")
        content.body = L("Triez les photos du jour, les années d'avant.")
        content.sound = .default
        // Permet d'ouvrir directement le tri du jour quand on touche la notification.
        content.userInfo = ["screen": "dailyTriage"]

        var comps = DateComponents()
        comps.hour = settings.dailyReminderHour
        comps.minute = settings.dailyReminderMinute
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: reminderIdentifier, content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }

    /// Annule la notification quotidienne.
    func cancelSchedule() {
        center.removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])
    }

    // MARK: - Aujourd'hui

    /// Jour et mois d'aujourd'hui (sans l'année).
    static func todayDayMonth() -> DayMonth {
        let comps = Calendar.current.dateComponents([.day, .month], from: Date())
        return DayMonth.clamped(day: comps.day ?? 1, month: comps.month ?? 1)
    }

    /// Texte du jour et du mois (par exemple « 31 décembre »).
    static func todayDateText() -> String {
        todayDayMonth().text
    }

    /// Photos et vidéos du jour et du mois actuels prises lors des années précédentes,
    /// hors éléments déjà gardés ou dans la liste à supprimer.
    static func todayItems() -> [MediaItem] {
        let today = todayDayMonth()
        let currentYear = Calendar.current.component(.year, from: Date())
        let store = LibraryStore.shared
        return PhotoLibraryService.shared.items.filter { item in
            guard !store.isExcluded(item.id) else { return false }
            guard let date = item.creationDate else { return false }
            guard today.matches(date) else { return false }
            let year = Calendar.current.component(.year, from: date)
            return year < currentYear
        }.sorted { $0.sortDate > $1.sortDate }
    }
}
