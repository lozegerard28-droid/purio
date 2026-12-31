//
//  LocalizationTables.swift
//  Purio
//
//  Tables de traduction par langue (le français est la langue source, sans table).
//  Chaque fichier LocalizationTables_xx.swift étend LocalizationTables avec sa table.
//

import Foundation

enum LocalizationTables {
    /// Code langue → (texte français → traduction)
    static let values: [String: [String: String]] = [
        "en": LocalizationTables.t_en,
        "de": LocalizationTables.t_de,
        "es": LocalizationTables.t_es,
        "it": LocalizationTables.t_it,
        "pt": LocalizationTables.t_pt,
        "nl": LocalizationTables.t_nl,
        "pl": LocalizationTables.t_pl,
        "ru": LocalizationTables.t_ru,
        "uk": LocalizationTables.t_uk,
        "tr": LocalizationTables.t_tr,
        "ar": LocalizationTables.t_ar,
        "zh": LocalizationTables.t_zh,
        "ja": LocalizationTables.t_ja,
        "ko": LocalizationTables.t_ko,
        "zh-Hant": LocalizationTables.t_zh_Hant,
        "pt-PT": LocalizationTables.t_pt_PT,
        "ca": LocalizationTables.t_ca,
        "sv": LocalizationTables.t_sv,
        "da": LocalizationTables.t_da,
        "nb": LocalizationTables.t_nb,
        "fi": LocalizationTables.t_fi,
        "cs": LocalizationTables.t_cs,
        "sk": LocalizationTables.t_sk,
        "hr": LocalizationTables.t_hr,
        "ro": LocalizationTables.t_ro,
        "hu": LocalizationTables.t_hu,
        "el": LocalizationTables.t_el,
        "he": LocalizationTables.t_he,
        "hi": LocalizationTables.t_hi,
        "th": LocalizationTables.t_th,
        "vi": LocalizationTables.t_vi,
        "id": LocalizationTables.t_id,
        "ms": LocalizationTables.t_ms
    ]
}
