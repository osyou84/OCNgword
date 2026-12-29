import Foundation

/// The set of languages for which OCNgword ships a bundled dictionary.
///
/// The raw value follows BCP-47 style tags so it can be matched against
/// `Locale.preferredLanguages` or a user's selected app language.
public enum NgwordLocale: String, CaseIterable, Codable, Sendable {
    /// Japanese (日本語). Covers hiragana / katakana / kanji / romaji spellings.
    case japanese = "ja"
    /// English. Covers common profanity, slurs and leetspeak spellings.
    case english = "en"
    /// Simplified Chinese (简体中文).
    case simplifiedChinese = "zh-Hans"
    /// Traditional Chinese (繁體中文).
    case traditionalChinese = "zh-Hant"
    /// Korean (한국어).
    case korean = "ko"
    /// French (Français).
    case french = "fr"

    /// The base name of the bundled JSON resource for this locale.
    var resourceName: String { "ngwords-\(rawValue)" }

    /// Best-effort mapping from a system/app language code to a bundled locale.
    ///
    /// Accepts values such as `"ja"`, `"ja-JP"`, `"en_US"`, `"zh-Hans-CN"`,
    /// `"zh"`, `"zh-TW"`, `"ko-KR"`, `"fr-FR"`. Returns `nil` when no dictionary matches.
    public static func resolve(languageCode code: String) -> NgwordLocale? {
        let normalized = code.replacingOccurrences(of: "_", with: "-").lowercased()

        if normalized.hasPrefix("ja") { return .japanese }
        if normalized.hasPrefix("en") { return .english }
        if normalized.hasPrefix("ko") { return .korean }
        if normalized.hasPrefix("fr") { return .french }

        if normalized.hasPrefix("zh") {
            // Script or region hints that mean Traditional Chinese.
            if normalized.contains("hant")
                || normalized.contains("tw")
                || normalized.contains("hk")
                || normalized.contains("mo") {
                return .traditionalChinese
            }
            return .simplifiedChinese
        }
        return nil
    }

    /// Resolves the locales matching the current device language preferences,
    /// always falling back to at least `english` when nothing else matches.
    public static func preferred() -> [NgwordLocale] {
        var resolved: [NgwordLocale] = []
        for code in Locale.preferredLanguages {
            if let locale = resolve(languageCode: code), !resolved.contains(locale) {
                resolved.append(locale)
            }
        }
        if resolved.isEmpty { resolved = [.english] }
        return resolved
    }
}
