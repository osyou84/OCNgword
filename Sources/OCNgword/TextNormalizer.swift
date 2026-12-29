import Foundation

/// Normalizes text according to a set of ``NgwordOptions`` while remembering
/// which `Character` of the original text every normalized scalar came from.
///
/// The input and the dictionary words go through the same transformation, so
/// detection and masking always agree with each other.
struct TextNormalizer: Sendable {

    /// One normalized scalar and the range of original characters it covers.
    struct Unit {
        var scalar: Unicode.Scalar
        let start: Int
        var end: Int
    }

    /// Consecutive identical scalars. `count` is always 1 unless
    /// ``NgwordOptions/collapseRepeats`` is enabled.
    struct Run {
        let scalar: Unicode.Scalar
        var count: Int
        let start: Int
        var end: Int
    }

    /// The order in which leetspeak folding and separator handling are applied.
    enum Variant {
        /// Separators are recognized first, so only the remaining characters
        /// are folded (`fuck!` → `fuck`).
        case separatorsFirst
        /// Leetspeak is folded first, so symbols such as `!` become letters
        /// (`sh!t` → `shit`).
        case leetFirst
    }

    let options: NgwordOptions

    var variants: [Variant] {
        options.normalizeLeetspeak ? [.separatorsFirst, .leetFirst] : [.separatorsFirst]
    }

    /// Characters treated as separators (removed / used as token boundaries).
    private static let separators: CharacterSet = CharacterSet.whitespacesAndNewlines
        .union(.punctuationCharacters)
        .union(.symbols)

    /// Leetspeak → letter substitutions.
    private static let leetMap: [Unicode.Scalar: Unicode.Scalar] = [
        "0": "o", "1": "i", "3": "e", "4": "a",
        "5": "s", "7": "t", "8": "b", "9": "g",
        "@": "a", "$": "s", "!": "i", "|": "i",
        "+": "t", "(": "c", "€": "e", "£": "l",
    ]

    /// Cyrillic / Greek lowercase letters that look like Latin letters.
    private static let homoglyphMap: [Unicode.Scalar: Unicode.Scalar] = [
        // Cyrillic
        "\u{0430}": "a", "\u{0435}": "e", "\u{043E}": "o", "\u{0440}": "p",
        "\u{0441}": "c", "\u{0443}": "y", "\u{0445}": "x", "\u{0456}": "i",
        "\u{0458}": "j", "\u{0455}": "s", "\u{043A}": "k", "\u{04BB}": "h",
        "\u{0501}": "d", "\u{051B}": "q", "\u{051D}": "w", "\u{04CF}": "l",
        // Greek
        "\u{03B1}": "a", "\u{03BF}": "o", "\u{03B9}": "i", "\u{03BA}": "k",
        "\u{03BD}": "v", "\u{03C1}": "p", "\u{03C5}": "u", "\u{03C7}": "x",
    ]

    /// The vowel each kana ends in, used to spell out the prolonged sound mark.
    /// `ん` and `っ` have none.
    private static let kanaVowels: [Unicode.Scalar: Unicode.Scalar] = {
        let rows: [(vowel: Unicode.Scalar, kana: String)] = [
            ("あ", "ぁあかがさざただなはばぱまゃやらゎわゕヷ"),
            ("い", "ぃいきぎしじちぢにひびぴみりゐヸ"),
            ("う", "ぅうくぐすずつづぬふぶぷむゅゆるゔ"),
            ("え", "ぇえけげせぜてでねへべぺめれゑゖヹ"),
            ("お", "ぉおこごそぞとどのほぼぽもょよろをヺ"),
        ]
        var vowels: [Unicode.Scalar: Unicode.Scalar] = [:]
        for row in rows {
            for scalar in row.kana.unicodeScalars {
                vowels[scalar] = row.vowel
            }
        }
        return vowels
    }()

    // MARK: - Normalization

    /// Normalizes `characters`. Separators are kept; see ``runs(_:variant:splittingTokens:)``.
    func units(_ characters: [Character]) -> [Unit] {
        var units: [Unit] = []
        units.reserveCapacity(characters.count)
        var cache: [String: [Unicode.Scalar]] = [:]

        for segment in segments(characters) {
            let scalars: [Unicode.Scalar]
            if let ascii = Self.singleASCII(segment.text) {
                scalars = [options.caseInsensitive ? Self.lowercasedASCII(ascii) : ascii]
            } else if let cached = cache[segment.text] {
                scalars = cached
            } else {
                scalars = transform(segment.text)
                cache[segment.text] = scalars
            }
            for scalar in scalars {
                Self.append(Unit(scalar: scalar, start: segment.start, end: segment.end), to: &units)
            }
        }
        return units
    }

    /// Applies one leetspeak variant and separator handling to `units`.
    ///
    /// - Parameter splittingTokens: When `true`, separators delimit tokens.
    ///   Otherwise the result has at most one element, and separators are
    ///   removed or kept according to ``NgwordOptions/ignoreSeparators``.
    func runs(_ units: [Unit], variant: Variant, splittingTokens: Bool) -> [[Run]] {
        var tokens: [[Run]] = []
        var current: [Run] = []

        for unit in units {
            var scalar = unit.scalar
            var isSeparator = Self.isSeparator(scalar)
            if options.normalizeLeetspeak, variant == .leetFirst || !isSeparator,
               let letter = Self.leetMap[scalar] {
                scalar = letter
                isSeparator = false
            }

            if isSeparator {
                if splittingTokens {
                    if !current.isEmpty {
                        tokens.append(current)
                        current = []
                    }
                    continue
                }
                if options.ignoreSeparators { continue }
            }

            // Done here rather than per character so that separators and
            // invisible characters before the mark do not hide its vowel.
            if options.foldKanaType, scalar == "\u{30FC}",
               let previous = current.last?.scalar, let vowel = Self.kanaVowels[previous] {
                scalar = vowel
            }

            if options.collapseRepeats, let last = current.indices.last, current[last].scalar == scalar {
                current[last].count += 1
                current[last].end = unit.end
            } else {
                current.append(Run(scalar: scalar, count: 1, start: unit.start, end: unit.end))
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    // MARK: - Steps

    /// The visible text of one or more original characters that must be
    /// normalized together.
    private struct Segment {
        var text: String
        let start: Int
        var end: Int
    }

    /// Drops invisible scalars and reattaches combining marks that were cut off
    /// from their base character by one (e.g. `は` + U+200B + U+3099).
    private func segments(_ characters: [Character]) -> [Segment] {
        var segments: [Segment] = []
        segments.reserveCapacity(characters.count)

        for (index, character) in characters.enumerated() {
            var visible = String.UnicodeScalarView()
            for scalar in character.unicodeScalars where !Self.isInvisible(scalar) {
                visible.append(scalar)
            }
            guard let first = visible.first else { continue }

            if Self.isCombining(first), let last = segments.indices.last {
                segments[last].text.unicodeScalars.append(contentsOf: visible)
                segments[last].end = index + 1
            } else {
                segments.append(Segment(text: String(visible), start: index, end: index + 1))
            }
        }
        return segments
    }

    /// The order-sensitive normalization of a single segment.
    private func transform(_ input: String) -> [Unicode.Scalar] {
        // NFKC compatibility mapping folds full-width ↔ half-width forms.
        var text = options.normalizeWidth
            ? input.precomposedStringWithCompatibilityMapping
            : input
        // Scalars are compared one by one, so canonical equivalents must be
        // composed. Foundation's NFKC does not always do it (`ﾊﾞ` stays
        // decomposed).
        text = text.precomposedStringWithCanonicalMapping
        if options.caseInsensitive {
            text = text.lowercased()
        }
        if options.foldKanaType {
            text = Self.foldingKatakana(text)
        }
        if options.ignoreDiacritics {
            text = text.folding(options: .diacriticInsensitive, locale: nil)
        }
        text = text.precomposedStringWithCanonicalMapping
        if options.foldHomoglyphs {
            return text.unicodeScalars.map { Self.homoglyphMap[$0] ?? $0 }
        }
        return Array(text.unicodeScalars)
    }

    /// Folds katakana down to hiragana. The prolonged sound mark `ー` is
    /// handled later, in ``runs(_:variant:splittingTokens:)``.
    private static func foldingKatakana(_ input: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in input.unicodeScalars {
            switch scalar.value {
            case 0x30A1...0x30F6, 0x30FD...0x30FE:
                result.append(Unicode.Scalar(scalar.value - 0x60) ?? scalar)
            default:
                result.append(scalar)
            }
        }
        return String(result)
    }

    /// Appends `unit`, composing adjacent conjoining Hangul jamo (L+V, LV+T).
    /// This makes separately typed letters such as `ㅅㅣ` equal to `시`.
    private static func append(_ unit: Unit, to units: inout [Unit]) {
        if let last = units.indices.last {
            let previous = units[last].scalar.value
            let next = unit.scalar.value
            var composed: UInt32?

            if (0x1100...0x1112).contains(previous), (0x1161...0x1175).contains(next) {
                composed = 0xAC00 + ((previous - 0x1100) * 21 + (next - 0x1161)) * 28
            } else if (0xAC00...0xD7A3).contains(previous), (previous - 0xAC00) % 28 == 0,
                      (0x11A8...0x11C2).contains(next) {
                composed = previous + (next - 0x11A7)
            }

            if let composed, let scalar = Unicode.Scalar(composed) {
                units[last].scalar = scalar
                units[last].end = unit.end
                return
            }
        }
        units.append(unit)
    }

    // MARK: - Scalar classification

    /// Zero-width and control characters that can be inserted to evade
    /// matching. Whitespace controls (newline, tab) remain separators.
    private static func isInvisible(_ scalar: Unicode.Scalar) -> Bool {
        if scalar == "\u{200B}" { return true }
        let properties = scalar.properties
        if properties.isWhitespace { return false }
        if properties.isDefaultIgnorableCodePoint { return true }
        let category = properties.generalCategory
        return category == .format || category == .control
    }

    private static func isCombining(_ scalar: Unicode.Scalar) -> Bool {
        // Half-width (semi-)voiced sound marks are letters, but combine too.
        if scalar.value == 0xFF9E || scalar.value == 0xFF9F { return true }
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: return true
        default: return false
        }
    }

    private static func isSeparator(_ scalar: Unicode.Scalar) -> Bool {
        separators.contains(scalar)
    }

    private static func singleASCII(_ text: String) -> Unicode.Scalar? {
        guard text.utf8.count == 1, let scalar = text.unicodeScalars.first else { return nil }
        return scalar
    }

    private static func lowercasedASCII(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        ("A"..."Z").contains(scalar) ? Unicode.Scalar(UInt8(scalar.value) + 32) : scalar
    }
}
