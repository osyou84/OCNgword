import Foundation

/// A reusable NG-word (banned nickname / profanity) filter.
///
/// ```swift
/// // Japanese + English, substring matching.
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
public final class NgwordFilter: Sendable {

    private let options: NgwordOptions
    private let normalizer: TextNormalizer
    /// Active words, in registration order.
    private let entries: [NgwordMatch]
    /// Banned words, one index per normalization variant. Ids index `entries`.
    private let banned: [PatternIndex]
    /// Allowlisted words, one index per normalization variant.
    private let allowed: [PatternIndex]

    // MARK: - Init

    /// Creates a filter from the bundled dictionaries.
    ///
    /// - Parameters:
    ///   - locales: Which bundled dictionaries to load. Defaults to every
    ///     bundled language.
    ///   - options: Matching / normalization configuration. Defaults to
    ///     ``NgwordOptions/default``.
    ///   - additionalWords: Extra words to block, beyond the dictionaries.
    ///     Always ``NgwordCategory/insult`` / ``NgwordSeverity/high``, and not
    ///     affected by ``NgwordOptions/categories`` or
    ///     ``NgwordOptions/minimumSeverity``.
    ///   - allowlist: Words that should not be flagged. A banned word is ignored
    ///     only where it lies entirely inside an occurrence of one of these.
    ///     In ``NgwordMatchingMode/exact`` and ``NgwordMatchingMode/wholeWord``
    ///     the whole input or token must be the allowlisted word.
    public convenience init(
        locales: [NgwordLocale] = NgwordLocale.allCases,
        options: NgwordOptions = .default,
        additionalWords: [String] = [],
        allowlist: [String] = []
    ) {
        self.init(
            rawEntries: locales.flatMap { NgwordDictionary.entries(for: $0) },
            additionalWords: additionalWords,
            options: options,
            allowlist: allowlist
        )
    }

    /// Designated initializer working directly on raw entries, so that tests can
    /// supply their own dictionaries.
    init(
        rawEntries: [RawNgwordEntry],
        additionalWords: [String] = [],
        options: NgwordOptions = .default,
        allowlist: [String] = []
    ) {
        self.options = options
        let normalizer = TextNormalizer(options: options)
        self.normalizer = normalizer

        /// The normalized forms of `word`, one per variant.
        func forms(_ word: String) -> [[PatternIndex.Token]] {
            let units = normalizer.units(Array(word))
            return normalizer.variants.map { variant in
                normalizer.runs(units, variant: variant, splittingTokens: false)
                    .joined()
                    .map { PatternIndex.Token(scalar: $0.scalar, count: $0.count) }
            }
        }

        var entries: [NgwordMatch] = []
        var entryForms: [[[PatternIndex.Token]]] = []
        var positions: [[[PatternIndex.Token]]: Int] = [:]

        // Words that normalize identically share one entry: the most severe
        // one wins (the first on a tie), at the position of the first.
        func register(_ match: NgwordMatch) {
            let key = forms(match.word)
            guard key.contains(where: { !$0.isEmpty }) else { return }
            if let position = positions[key] {
                if match.severity > entries[position].severity {
                    entries[position] = match
                }
            } else {
                positions[key] = entries.count
                entries.append(match)
                entryForms.append(key)
            }
        }

        for word in additionalWords {
            register(NgwordMatch(word: word, category: .insult, severity: .high, locale: nil))
        }
        for raw in rawEntries {
            guard raw.severity >= options.minimumSeverity else { continue }
            if let categories = options.categories, !categories.contains(raw.category) {
                continue
            }
            register(NgwordMatch(
                word: raw.word,
                category: raw.category,
                severity: raw.severity,
                locale: raw.locale
            ))
        }

        func index(_ words: [[[PatternIndex.Token]]]) -> [PatternIndex] {
            normalizer.variants.indices.map { variant in
                var index = PatternIndex()
                for (id, forms) in words.enumerated() {
                    index.insert(forms[variant], id: id)
                }
                return index
            }
        }

        self.entries = entries
        self.banned = index(entryForms)
        self.allowed = index(allowlist.map(forms))
    }

    // MARK: - Public API

    /// The number of active dictionary entries after filtering by the options.
    public var wordCount: Int { entries.count }

    /// `true` when `text` contains at least one banned word.
    public func contains(_ text: String) -> Bool {
        var found = false
        forEachOccurrence(in: Array(text)) { _, _ in
            found = true
            return false
        }
        return found
    }

    /// The inverse of ``contains(_:)`` — convenient for nickname validation.
    public func isAcceptable(_ text: String) -> Bool {
        !contains(text)
    }

    /// The first of ``matches(in:)``, or `nil`. "First" refers to the order the
    /// words were registered in, not their position in `text`.
    public func firstMatch(in text: String) -> NgwordMatch? {
        matches(in: text).first
    }

    /// Every distinct banned word found in `text`, in registration order:
    /// additional words first, then the dictionaries in `locales` order.
    public func matches(in text: String) -> [NgwordMatch] {
        var ids = Set<Int>()
        forEachOccurrence(in: Array(text)) { id, _ in
            ids.insert(id)
            return true
        }
        return ids.sorted().map { entries[$0] }
    }

    /// Validates `text`, returning both the boolean result and all matches.
    public func validate(_ text: String) -> NgwordValidationResult {
        let found = matches(in: text)
        return NgwordValidationResult(isValid: found.isEmpty, matches: found)
    }

    /// Returns `text` with every detected banned word replaced by `mask`.
    ///
    /// Masking covers exactly what detection finds under the same options and
    /// allowlist. One `mask` is written per original character, including any
    /// separators or invisible characters inside a match (`f.u.c.k` →
    /// `*******`).
    public func sanitized(_ text: String, mask: Character = "*") -> String {
        var characters = Array(text)
        var masked = [Bool](repeating: false, count: characters.count)
        forEachOccurrence(in: characters) { _, range in
            for position in range {
                masked[position] = true
            }
            return true
        }
        for position in characters.indices where masked[position] {
            characters[position] = mask
        }
        return String(characters)
    }

    // MARK: - Matching

    /// Calls `body` for every banned word occurrence that the allowlist does not
    /// cover, until it returns `false`.
    private func forEachOccurrence(
        in characters: [Character],
        _ body: (_ id: Int, _ range: Range<Int>) -> Bool
    ) {
        guard !entries.isEmpty, !characters.isEmpty else { return }

        let units = normalizer.units(characters)
        let anchored = options.matchingMode != .contains
        let streams = normalizer.variants.map {
            normalizer.runs(units, variant: $0, splittingTokens: options.matchingMode == .wholeWord)
        }

        var allowedRanges: [Range<Int>] = []
        for (tokens, index) in zip(streams, allowed) {
            for runs in tokens {
                index.scan(runs, anchored: anchored) { _, range in
                    allowedRanges.append(range)
                    return true
                }
            }
        }
        let coverage = RangeCoverage(allowedRanges)

        for (tokens, index) in zip(streams, banned) {
            for runs in tokens {
                let finished = index.scan(runs, anchored: anchored) { id, range in
                    coverage.covers(range) || body(id, range)
                }
                guard finished else { return }
            }
        }
    }
}

/// Answers whether a single one of a set of ranges contains a given range.
private struct RangeCoverage {
    private let starts: [Int]
    /// `furthestEnds[i]` is the largest end among the first `i + 1` ranges.
    private let furthestEnds: [Int]

    init(_ ranges: [Range<Int>]) {
        let sorted = ranges.sorted { $0.lowerBound < $1.lowerBound }
        var furthest = 0
        starts = sorted.map(\.lowerBound)
        furthestEnds = sorted.map { range in
            furthest = max(furthest, range.upperBound)
            return furthest
        }
    }

    func covers(_ range: Range<Int>) -> Bool {
        // Binary search for the number of ranges starting at or before `range`.
        var low = 0
        var high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if starts[middle] <= range.lowerBound {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 && furthestEnds[low - 1] >= range.upperBound
    }
}
