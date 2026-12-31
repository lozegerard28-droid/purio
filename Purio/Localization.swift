//
//  Localization.swift
//  Purio
//
//  Interface multilingue : le français est la langue source, chaque texte
//  passe par L("...") et les tables embarquées donnent la traduction.
//  35 langues : la langue de l'iPhone (« Système ») ou un choix manuel.
//

import Foundation

// MARK: - Fonctions raccourcies

func L(_ key: String) -> String {
    Localizer.shared.translate(key)
}

func LF(_ key: String, _ args: CVarArg...) -> String {
    String(format: Localizer.shared.translate(key), locale: Locale.current, arguments: args)
}

func LCount(_ one: String, _ many: String, _ count: Int) -> String {
    LF(count == 1 ? one : many, count)
}

// MARK: - Langues

enum AppLanguage: String, CaseIterable {
    case system
    case french = "fr"
    case english = "en"
    case german = "de"
    case spanish = "es"
    case italian = "it"
    case portuguese = "pt"
    case dutch = "nl"
    case polish = "pl"
    case russian = "ru"
    case ukrainian = "uk"
    case turkish = "tr"
    case arabic = "ar"
    case chinese = "zh"
    case japanese = "ja"
    case korean = "ko"
    case chineseTraditional = "zh-Hant"
    case portuguesePT = "pt-PT"
    case catalan = "ca"
    case swedish = "sv"
    case danish = "da"
    case norwegian = "nb"
    case finnish = "fi"
    case czech = "cs"
    case slovak = "sk"
    case croatian = "hr"
    case romanian = "ro"
    case hungarian = "hu"
    case greek = "el"
    case hebrew = "he"
    case hindi = "hi"
    case thai = "th"
    case vietnamese = "vi"
    case indonesian = "id"
    case malay = "ms"

    static let storageKey = "purio.language"

    static var stored: AppLanguage {
        get { AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: storageKey) }
    }

    /// Langue réellement utilisée (« Système » → langue de l'iPhone si elle est disponible, sinon anglais).
    var resolved: AppLanguage {
        guard self == .system else { return self }
        for pref in Locale.preferredLanguages {
            let lower = pref.lowercased()
            if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
                return .chineseTraditional
            }
            if lower.hasPrefix("pt-pt") { return .portuguesePT }
            if lower.hasPrefix("no") || lower.hasPrefix("nn") { return .norwegian }
            if lower.hasPrefix("iw") { return .hebrew }
            if lower.hasPrefix("in-") || lower == "in" { return .indonesian }
            let p = String(lower.prefix(2))
            if p == "zh" { return .chinese }
            if let lang = AppLanguage(rawValue: p) { return lang }
        }
        return .english
    }

    /// Nom de la langue dans sa propre langue.
    var nativeName: String {
        switch self {
        case .system: return L("Système")
        case .french: return "Français"
        case .english: return "English"
        case .german: return "Deutsch"
        case .spanish: return "Español"
        case .italian: return "Italiano"
        case .portuguese: return "Português"
        case .dutch: return "Nederlands"
        case .polish: return "Polski"
        case .russian: return "Русский"
        case .ukrainian: return "Українська"
        case .turkish: return "Türkçe"
        case .arabic: return "العربية"
        case .chinese: return "中文（简体）"
        case .japanese: return "日本語"
        case .korean: return "한국어"
        case .chineseTraditional: return "中文（繁體）"
        case .portuguesePT: return "Português (Portugal)"
        case .catalan: return "Català"
        case .swedish: return "Svenska"
        case .danish: return "Dansk"
        case .norwegian: return "Norsk"
        case .finnish: return "Suomi"
        case .czech: return "Čeština"
        case .slovak: return "Slovenčina"
        case .croatian: return "Hrvatski"
        case .romanian: return "Română"
        case .hungarian: return "Magyar"
        case .greek: return "Ελληνικά"
        case .hebrew: return "עברית"
        case .hindi: return "हिन्दी"
        case .thai: return "ไทย"
        case .vietnamese: return "Tiếng Việt"
        case .indonesian: return "Bahasa Indonesia"
        case .malay: return "Bahasa Melayu"
        }
    }

    /// Identifiant de locale pour les dates et les noms de mois.
    var localeIdentifier: String {
        switch self {
        case .system: return Locale.current.identifier
        case .french: return "fr_FR"
        case .english: return "en_US"
        case .german: return "de_DE"
        case .spanish: return "es_ES"
        case .italian: return "it_IT"
        case .portuguese: return "pt_BR"
        case .dutch: return "nl_NL"
        case .polish: return "pl_PL"
        case .russian: return "ru_RU"
        case .ukrainian: return "uk_UA"
        case .turkish: return "tr_TR"
        case .arabic: return "ar_SA"
        case .chinese: return "zh_Hans_CN"
        case .japanese: return "ja_JP"
        case .korean: return "ko_KR"
        case .chineseTraditional: return "zh_Hant_TW"
        case .portuguesePT: return "pt_PT"
        case .catalan: return "ca_ES"
        case .swedish: return "sv_SE"
        case .danish: return "da_DK"
        case .norwegian: return "nb_NO"
        case .finnish: return "fi_FI"
        case .czech: return "cs_CZ"
        case .slovak: return "sk_SK"
        case .croatian: return "hr_HR"
        case .romanian: return "ro_RO"
        case .hungarian: return "hu_HU"
        case .greek: return "el_GR"
        case .hebrew: return "he_IL"
        case .hindi: return "hi_IN"
        case .thai: return "th_TH"
        case .vietnamese: return "vi_VN"
        case .indonesian: return "id_ID"
        case .malay: return "ms_MY"
        }
    }
}

// MARK: - Traducteur

final class Localizer {

    static let shared = Localizer()

    private(set) var language: AppLanguage = AppLanguage.stored.resolved
    private var cachedMonthSymbols: [String]?
    private var cachedShortMonthSymbols: [String]?
    private var cachedDateFormatter: DateFormatter?
    private var cachedMonthYearFormatter: DateFormatter?

    private init() {}

    func reload() {
        language = AppLanguage.stored.resolved
        cachedMonthSymbols = nil
        cachedShortMonthSymbols = nil
        cachedDateFormatter = nil
        cachedMonthYearFormatter = nil
    }

    var locale: Locale { Locale(identifier: language.localeIdentifier) }

    func translate(_ key: String) -> String {
        if language == .french { return key }
        if let value = LocalizationTables.values[language.rawValue]?[key] {
            return value
        }
        if let value = LocalizationTables.values["en"]?[key] {
            return value
        }
        return key
    }

    // MARK: Dates

    private func makeMonthSymbols() -> [String] {
        if let cached = cachedMonthSymbols { return cached }
        let formatter = DateFormatter()
        formatter.locale = locale
        let symbols = formatter.monthSymbols ?? []
        cachedMonthSymbols = symbols
        cachedShortMonthSymbols = formatter.shortMonthSymbols ?? []
        return symbols
    }

    func monthName(_ month: Int) -> String {
        let symbols = makeMonthSymbols()
        guard month >= 1, month <= symbols.count else { return "" }
        let raw = symbols[month - 1]
        // En français et dans plusieurs langues, les noms de mois sont en minuscules : on garde
        // la forme naturelle de la locale.
        return raw
    }

    func shortMonthName(_ month: Int) -> String {
        _ = makeMonthSymbols()
        let symbols = cachedShortMonthSymbols ?? []
        guard month >= 1, month <= symbols.count else { return "" }
        return symbols[month - 1]
    }

    func capitalizedMonthName(_ month: Int) -> String {
        let raw = monthName(month)
        guard let first = raw.first else { return raw }
        return String(first).uppercased() + raw.dropFirst()
    }

    func dateText(_ date: Date) -> String {
        if let cached = cachedDateFormatter {
            return cached.string(from: date)
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        cachedDateFormatter = formatter
        return formatter.string(from: date)
    }

    func monthYearText(year: Int, month: Int) -> String {
        if cachedMonthYearFormatter == nil {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
            cachedMonthYearFormatter = formatter
        }
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        let date = Calendar.current.date(from: comps) ?? Date()
        return cachedMonthYearFormatter?.string(from: date) ?? "\(month)/\(year)"
    }
}
