import Foundation

/// A single banned word found inside a piece of text.
public struct NgwordMatch: Sendable, Hashable {
    /// The original dictionary word that matched (as stored, before normalization).
    public let word: String
    /// The classification of the matched word.
    public let category: NgwordCategory
    /// How severe the match is.
    public let severity: NgwordSeverity
    /// The dictionary the word came from, or `nil` for caller-supplied words.
    public let locale: NgwordLocale?

    public init(
        word: String,
        category: NgwordCategory,
        severity: NgwordSeverity,
        locale: NgwordLocale?
    ) {
        self.word = word
        self.category = category
        self.severity = severity
        self.locale = locale
    }
}

/// The result of validating a string against a ``NgwordFilter``.
public struct NgwordValidationResult: Sendable, Hashable {
    /// `true` when no banned word was found.
    public let isValid: Bool
    /// Every banned word found (empty when `isValid` is `true`).
    public let matches: [NgwordMatch]

    public init(isValid: Bool, matches: [NgwordMatch]) {
        self.isValid = isValid
        self.matches = matches
    }

    /// The highest severity among the matches, if any.
    public var highestSeverity: NgwordSeverity? {
        matches.map(\.severity).max()
    }
}
