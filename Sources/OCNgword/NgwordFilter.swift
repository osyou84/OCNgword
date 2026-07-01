import Foundation

/// A reusable NG-word (banned nickname / profanity) filter.
///
/// `NgwordFilter` unifies the different detection strategies previously baked
/// into individual apps into one configurable engine backed by curated,
/// per-language dictionaries.
///
/// ```swift
/// // Japanese + English, substring matching, all normalization on.
/// let filter = NgwordFilter(locales: [.japanese, .english])
///
/// filter.contains("this is fuck")        // true
/// filter.isAcceptable("ふつうのなまえ")     // true
/// filter.validate("ばか").matches         // [NgwordMatch(word: "ばか", ...)]
/// filter.sanitized("you idiot")          // "you *****"
/// ```
///
/// A filter is immutable and thread-safe after construction, so a single
/// instance can be shared across an app.
public final class NgwordFilter: @unchecked Sendable {

    /// A dictionary word after normalization, ready for comparison.
    private struct PreparedEntry {
        let normalized: String
        let match: NgwordMatch
    }

    private let options: NgwordOptions
    private let normalizer: TextNormalizer
    private let entries: [PreparedEntry]
    /// Allowlisted terms (normalized). Removed from the input before matching
    /// so legitimate words that merely *contain* a banned substring
    /// (e.g. "Scunthorpe" containing "cunt") are not flagged.
    private let allowlist: [String]

    // MARK: - Init

    /// Creates a filter from the bundled dictionaries.
    ///
    /// - Parameters:
    ///   - locales: Which bundled dictionaries to load. Defaults to every
    ///     bundled language.
    ///   - options: Matching / normalization configuration. Defaults to
    ///     ``NgwordOptions/default``.
    ///   - additionalWords: Extra words to block, beyond the dictionaries.
    ///     Treated as ``NgwordCategory/insult`` / ``NgwordSeverity/high``.
    ///   - allowlist: Words that should never be flagged even if they contain a
    ///     banned substring.
    public convenience init(
        locales: [NgwordLocale] = NgwordLocale.allCases,
        options: NgwordOptions = .default,
        additionalWords: [String] = [],
        allowlist: [String] = []
    ) {
        // `locale` here is a placeholder; the designated initializer replaces it
        // with `nil` for any word present in `customWords`.
        let custom = additionalWords.map {
            RawNgwordEntry(word: $0, category: .insult, severity: .high, locale: .english)
        }
        self.init(
            rawEntries: locales.flatMap { NgwordDictionary.entries(for: $0) } + custom,
            customWords: Set(additionalWords),
            options: options,
            allowlist: allowlist
        )
    }

    /// Designated initializer working directly on raw entries. Exposed for
    /// tests and advanced callers that supply their own dictionaries.
    init(
        rawEntries: [RawNgwordEntry],
        customWords: Set<String> = [],
        options: NgwordOptions = .default,
        allowlist: [String] = []
    ) {
        self.options = options
        let normalizer = TextNormalizer(options: options)
        self.normalizer = normalizer

        var prepared: [PreparedEntry] = []
        prepared.reserveCapacity(rawEntries.count)
        var seen = Set<String>()

        for raw in rawEntries {
            guard raw.severity >= options.minimumSeverity else { continue }
            if let categories = options.categories, !categories.contains(raw.category) {
                continue
            }
            let normalized = normalizer.compact(raw.word)
            guard !normalized.isEmpty else { continue }

            // De-duplicate identical normalized forms, keeping the first
            // (dictionaries are ordered highest-priority first per locale list).
            guard seen.insert(normalized).inserted else { continue }

            let locale = customWords.contains(raw.word) ? nil : raw.locale
            prepared.append(
                PreparedEntry(
                    normalized: normalized,
                    match: NgwordMatch(
                        word: raw.word,
                        category: raw.category,
                        severity: raw.severity,
                        locale: locale
                    )
                )
            )
        }

        self.entries = prepared
        self.allowlist = allowlist
            .map { normalizer.compact($0) }
            .filter { !$0.isEmpty }
    }

    // MARK: - Public API

    /// The number of active dictionary entries after filtering by the options.
    public var wordCount: Int { entries.count }

    /// `true` when `text` contains at least one banned word.
    public func contains(_ text: String) -> Bool {
        firstMatch(in: text) != nil
    }

    /// The inverse of ``contains(_:)`` — convenient for nickname validation.
    public func isAcceptable(_ text: String) -> Bool {
        !contains(text)
    }

    /// The first banned word found, or `nil`.
    public func firstMatch(in text: String) -> NgwordMatch? {
        matches(in: text, stopAtFirst: true).first
    }

    /// Every distinct banned word found in `text`.
    public func matches(in text: String) -> [NgwordMatch] {
        matches(in: text, stopAtFirst: false)
    }

    /// Validates `text`, returning both the boolean result and all matches.
    public func validate(_ text: String) -> NgwordValidationResult {
        let found = matches(in: text)
        return NgwordValidationResult(isValid: found.isEmpty, matches: found)
    }

    /// Returns `text` with every detected banned word replaced by `mask`.
    ///
    /// Masking operates on the *original* text using case / width / diacritic
    /// insensitive search, so ordinary spellings are redacted. Words caught
    /// only via separator-stripping or leetspeak folding may not be masked;
    /// use ``contains(_:)`` / ``validate(_:)`` to *reject* such input instead.
    public func sanitized(_ text: String, mask: Character = "*") -> String {
        var result = text
        for found in matches(in: text) {
            while let range = result.range(
                of: found.word,
                options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive]
            ) {
                let length = result.distance(from: range.lowerBound, to: range.upperBound)
                result.replaceSubrange(range, with: String(repeating: mask, count: length))
            }
        }
        return result
    }

    // MARK: - Matching

    private func matches(in text: String, stopAtFirst: Bool) -> [NgwordMatch] {
        guard !entries.isEmpty, !text.isEmpty else { return [] }

        var results: [NgwordMatch] = []

        switch options.matchingMode {
        case .exact:
            let compact = normalizer.compact(text)
            guard !allowlist.contains(compact) else { return [] }
            for entry in entries where entry.normalized == compact {
                results.append(entry.match)
                if stopAtFirst { return results }
            }

        case .contains:
            var haystack = normalizer.compact(text)
            // Neutralize allowlisted terms so their inner substrings don't match.
            for allowed in allowlist {
                haystack = haystack.replacingOccurrences(of: allowed, with: "\u{0}")
            }
            for entry in entries where haystack.contains(entry.normalized) {
                results.append(entry.match)
                if stopAtFirst { return results }
            }

        case .wholeWord:
            let tokens = Set(normalizer.tokens(text).map { normalizer.compact($0) })
                .subtracting(allowlist)
            for entry in entries where tokens.contains(entry.normalized) {
                results.append(entry.match)
                if stopAtFirst { return results }
            }
        }

        return results
    }
}
