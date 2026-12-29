import Foundation

/// The set of languages for which OCNgword ships a bundled dictionary.
///
/// The raw value follows BCP-47 style tags so it can be matched against
/// `Locale.preferredLanguages` or a user's selected app language.
public enum NgwordLocale: String, CaseIterable, Codable, Sendable {
    /// Japanese (日本語). Covers hiragana / katakana / kanji / romaji spellings.
    case japanese = "ja"
    /// English. Covers common profanity and slurs.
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
    /// `"zh"`, `"zh-TW"`, `"ko-KR"`, `"fr-FR"`. The language part must match
    /// exactly. For Chinese, an explicit script (`Hans` / `Hant`) takes
    /// precedence over the region. Returns `nil` when no dictionary matches.
    public static func resolve(languageCode code: String) -> NgwordLocale? {
        let parts = code.replacingOccurrences(of: "_", with: "-")
            .lowercased()
            .split(separator: "-")

        switch parts.first {
        case "ja": return .japanese
        case "en": return .english
        case "ko": return .korean
        case "fr": return .french
        case "zh":
            let subtags = parts.dropFirst()
            if subtags.contains("hans") { return .simplifiedChinese }
            if subtags.contains("hant") { return .traditionalChinese }
            let isTraditionalRegion = subtags.contains { ["tw", "hk", "mo"].contains($0) }
            return isTraditionalRegion ? .traditionalChinese : .simplifiedChinese
        default:
            return nil
        }
    }

    /// Resolves the locales matching the current device language preferences,
    /// falling back to `english` when none of them is supported.
    public static func preferred() -> [NgwordLocale] {
        preferred(from: Locale.preferredLanguages)
    }

    static func preferred(from languageCodes: [String]) -> [NgwordLocale] {
        var resolved: [NgwordLocale] = []
        for code in languageCodes {
            if let locale = resolve(languageCode: code), !resolved.contains(locale) {
                resolved.append(locale)
            }
        }
        return resolved.isEmpty ? [.english] : resolved
    }
}
