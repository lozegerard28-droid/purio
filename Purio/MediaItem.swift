//
//  MediaItem.swift
//  Purio
//
//  Élément de la photothèque (photo ou vidéo) et utilitaires de dates.
//

import Foundation

// MARK: - Jour + mois (indépendant de l'année)

struct DayMonth: Equatable, Hashable {
    var day: Int
    var month: Int

    /// Clé ordonnable : mois * 100 + jour.
    var key: Int { month * 100 + day }

    var text: String {
        "\(day) \(Localizer.shared.monthName(month))"
    }

    var shortText: String {
        "\(day) \(Localizer.shared.shortMonthName(month))"
    }

    static let maxDays: [Int] = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    static func clamped(day: Int, month: Int) -> DayMonth {
        let m = min(max(month, 1), 12)
        let maxDay = maxDays[m - 1]
        return DayMonth(day: min(max(day, 1), maxDay), month: m)
    }

    func matches(_ date: Date) -> Bool {
        let comps = Calendar.current.dateComponents([.day, .month], from: date)
        return comps.day == day && comps.month == month
    }

    /// La date tombe-t-elle dans la plage [start, end] ? (boucle autour du 31 décembre si besoin)
    static func isBetween(_ date: Date, start: DayMonth, end: DayMonth) -> Bool {
        let comps = Calendar.current.dateComponents([.day, .month], from: date)
        guard let d = comps.day, let m = comps.month else { return false }
        let value = m * 100 + d
        if start.key == end.key { return value == start.key }
        if start.key < end.key { return value >= start.key && value <= end.key }
        return value >= start.key || value <= end.key
    }
}

// MARK: - Filtre média

enum MediaFilter: String, CaseIterable {
    case all
    case photos
    case videos
    case screenshots
    case live

    var title: String {
        switch self {
        case .all: return L("Tout")
        case .photos: return L("Photos")
        case .videos: return L("Vidéos")
        case .screenshots: return L("Captures")
        case .live: return L("Live")
        }
    }

    var symbol: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .photos: return "photo.fill"
        case .videos: return "video.fill"
        case .screenshots: return "camera.fill"
        case .live: return "livephoto"
        }
    }

    func matches(_ item: MediaItem) -> Bool {
        switch self {
        case .all: return true
        case .photos: return !item.isVideo
        case .videos: return item.isVideo
        case .screenshots: return item.isScreenshot
        case .live: return item.isLivePhoto
        }
    }
}

// MARK: - Média

struct MediaItem: Equatable, Hashable {
    let id: String
    let isVideo: Bool
    let isLivePhoto: Bool
    let isScreenshot: Bool
    let creationDate: Date?
    let duration: TimeInterval
    let pixelWidth: Int
    let pixelHeight: Int
    let fileSize: Int64
    /// true quand le poids n'a pas pu être lu et a été estimé (il n'est alors
    /// jamais utilisé comme preuve pour les doublons exacts).
    var sizeIsEstimated: Bool = false

    var isPhoto: Bool { !isVideo }

    var sortDate: Date { creationDate ?? .distantPast }

    var dayMonth: DayMonth? {
        guard let date = creationDate else { return nil }
        let comps = Calendar.current.dateComponents([.day, .month, .year], from: date)
        guard let d = comps.day, let m = comps.month else { return nil }
        return DayMonth(day: d, month: m)
    }

    var year: Int? {
        guard let date = creationDate else { return nil }
        return Calendar.current.component(.year, from: date)
    }

    var monthKey: Int? {
        guard let date = creationDate else { return nil }
        let comps = Calendar.current.dateComponents([.year, .month], from: date)
        guard let y = comps.year, let m = comps.month else { return nil }
        return y * 100 + m
    }

    var pixels: Int { pixelWidth * pixelHeight }

    var bytesText: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    var durationText: String {
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var dateText: String {
        guard let date = creationDate else { return L("Date inconnue") }
        return Localizer.shared.dateText(date)
    }

    var kindTitle: String? {
        if isVideo { return L("Vidéo") }
        if isLivePhoto { return L("Live") }
        if isScreenshot { return L("Capture") }
        return nil
    }

    var kindSymbol: String? {
        if isVideo { return "video.fill" }
        if isLivePhoto { return "livephoto" }
        if isScreenshot { return "camera.fill" }
        return nil
    }

    var infoLine: String {
        var parts: [String] = []
        if isVideo { parts.append(durationText) }
        parts.append(bytesText)
        return parts.joined(separator: " · ")
    }

    var detailText: String {
        if isVideo {
            return "\(dateText) · \(durationText) · \(bytesText)"
        }
        return "\(dateText) · \(bytesText)"
    }
}
