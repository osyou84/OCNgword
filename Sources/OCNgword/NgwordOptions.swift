import Foundation

/// How the input text is compared against the dictionary.
public enum NgwordMatchingMode: Sendable {
    /// The whole (normalized) input must equal a dictionary word.
    /// Good for very permissive filters where only an exact banned nickname
    /// should be rejected.
    case exact
    /// The input, split into tokens on whitespace/punctuation, is checked
    /// token-by-token. Useful for space-separated languages (English) when you
    /// do not want substring false positives.
    ///
    /// - Note: CJK text rarely uses spaces, so `contains` is recommended there.
    case wholeWord
    /// A dictionary word appearing anywhere inside the input is a match.
    /// This is the strictest and most common mode for nickname filtering,
    /// because it also catches words hidden inside longer strings.
    case contains
}

/// Configuration for a ``NgwordFilter``.
///
/// Pick one of the presets, or set the individual flags. Invisible characters
/// (zero-width and control characters) are always ignored.
public struct NgwordOptions: Sendable, Equatable {

    /// The comparison strategy. Defaults to ``NgwordMatchingMode/contains``.
    public var matchingMode: NgwordMatchingMode

    /// Compare case-insensitively (`Fuck` == `fuck`). Default `true`.
    public var caseInsensitive: Bool

    /// Apply Unicode NFKC compatibility mapping so full-width and half-width
    /// forms collapse together (`ＦＵＣＫ` == `FUCK`, `ｶｽ` == `カス`). Default `true`.
    public var normalizeWidth: Bool

    /// Fold hiragana and katakana together so `ころす` matches `コロス`, and
    /// read the prolonged sound mark as the preceding vowel (`ニガー` ==
    /// `にがあ`). Default `true`.
    public var foldKanaType: Bool

    /// Strip diacritics so `shít` matches `shit`. Default `true`.
    public var ignoreDiacritics: Bool

    /// Remove whitespace, punctuation and symbols before matching so that
    /// evasion like `f.u.c.k` or `s h i t` is still caught. Default `true`.
    ///
    /// Dictionary words are normalized this way in every mode, but the input of
    /// ``NgwordMatchingMode/wholeWord`` is always split at separators.
    public var ignoreSeparators: Bool

    /// Map common leetspeak characters to letters (`0→o`, `1→i`, `3→e`,
    /// `4→a`, `5→s`, `7→t`, `8→b`, `9→g`, `@→a`, `$→s`, `!→i`, `|→i`, `+→t`,
    /// `(→c`, `€→e`, `£→l`). Default `false` because it can introduce false
    /// positives; enable for hostile environments.
    ///
    /// Symbols are tried both as separators and as letters, so `f!u!c!k`,
    /// `sh!t` and `fuck!` are all caught.
    public var normalizeLeetspeak: Bool

    /// Accept a character repeated more often than in the dictionary word
    /// (`fuuuck` matches `fuck`). Fewer repeats never match, so `as` does not
    /// match `ass`. Default `false`.
    public var collapseRepeats: Bool

    /// Ignore any matched word whose severity is below this value.
    /// Default ``NgwordSeverity/low`` (block everything).
    public var minimumSeverity: NgwordSeverity

    /// Restrict matching to these categories. `nil` means "all categories".
    public var categories: Set<NgwordCategory>?

    /// Treat Cyrillic and Greek lowercase letters that look like Latin letters
    /// as those letters (`fuсk` with a Cyrillic `с` == `fuck`). Default `false`.
    public var foldHomoglyphs: Bool

    public init(
        matchingMode: NgwordMatchingMode = .contains,
        caseInsensitive: Bool = true,
        normalizeWidth: Bool = true,
        foldKanaType: Bool = true,
        ignoreDiacritics: Bool = true,
        ignoreSeparators: Bool = true,
        normalizeLeetspeak: Bool = false,
        collapseRepeats: Bool = false,
        minimumSeverity: NgwordSeverity = .low,
        categories: Set<NgwordCategory>? = nil,
        foldHomoglyphs: Bool = false
    ) {
        self.matchingMode = matchingMode
        self.caseInsensitive = caseInsensitive
        self.normalizeWidth = normalizeWidth
        self.foldKanaType = foldKanaType
        self.ignoreDiacritics = ignoreDiacritics
        self.ignoreSeparators = ignoreSeparators
        self.normalizeLeetspeak = normalizeLeetspeak
        self.collapseRepeats = collapseRepeats
        self.minimumSeverity = minimumSeverity
        self.categories = categories
        self.foldHomoglyphs = foldHomoglyphs
    }
}

public extension NgwordOptions {

    /// Balanced defaults: substring matching with width / kana / diacritic /
    /// separator normalization. Recommended for most nickname filters.
    static var `default`: NgwordOptions { NgwordOptions() }

    /// Maximum recall. Adds leetspeak folding, repeat collapsing and homoglyph
    /// folding on top of the defaults to defeat deliberate evasion. May produce
    /// more false positives, so pair it with an allowlist.
    static var strict: NgwordOptions {
        var options = NgwordOptions()
        options.normalizeLeetspeak = true
        options.collapseRepeats = true
        options.foldHomoglyphs = true
        return options
    }

    /// Minimal filtering: whole-word matching, ignoring low-severity words.
    /// Suitable for freer-form communities where only serious terms are blocked.
    static var lenient: NgwordOptions {
        var options = NgwordOptions()
        options.matchingMode = .wholeWord
        options.minimumSeverity = .medium
        return options
    }

    /// Only reject a nickname that, once normalized, *equals* a banned word.
    static var exactMatch: NgwordOptions {
        var options = NgwordOptions()
        options.matchingMode = .exact
        return options
    }
}
