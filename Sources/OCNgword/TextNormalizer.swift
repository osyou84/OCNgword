import Foundation

/// Normalizes text according to a set of ``NgwordOptions`` so that the same
/// transformation can be applied to both the input and the dictionary words.
///
/// Both sides *must* be normalized identically, otherwise matches will be
/// missed. ``NgwordFilter`` guarantees this by normalizing every dictionary
/// word with the same normalizer it uses for input.
struct TextNormalizer {

    let options: NgwordOptions

    /// Characters treated as separators (removed / used as token boundaries).
    private static let separators: CharacterSet = CharacterSet.whitespacesAndNewlines
        .union(.punctuationCharacters)
        .union(.symbols)

    /// Leetspeak → letter substitutions.
    private static let leetMap: [Character: Character] = [
        "0": "o", "1": "i", "3": "e", "4": "a",
        "5": "s", "7": "t", "8": "b", "9": "g",
        "@": "a", "$": "s", "!": "i", "|": "i",
        "+": "t", "(": "c", "€": "e", "£": "l",
    ]

    /// The shared, order-sensitive normalization applied to every string.
    private func base(_ input: String) -> String {
        var text = input

        if options.normalizeWidth {
            // NFKC compatibility mapping folds full-width ↔ half-width forms.
            text = text.precomposedStringWithCompatibilityMapping
        }
        if options.caseInsensitive {
            text = text.lowercased()
        }
        if options.foldKanaType {
            // Fold katakana down to hiragana so both compare equal.
            text = text.applyingTransform(.hiraganaToKatakana, reverse: true) ?? text
        }
        if options.ignoreDiacritics {
            text = text.folding(options: .diacriticInsensitive, locale: nil)
        }
        if options.normalizeLeetspeak {
            text = String(text.map { Self.leetMap[$0] ?? $0 })
        }
        if options.collapseRepeats {
            text = Self.collapseRepeats(text)
        }
        return text
    }

    /// A single, comparable string with separators removed.
    /// Used for ``NgwordMatchingMode/exact`` and ``NgwordMatchingMode/contains``.
    func compact(_ input: String) -> String {
        let normalized = base(input)
        guard options.ignoreSeparators else { return normalized }
        var result = ""
        result.unicodeScalars.reserveCapacity(normalized.unicodeScalars.count)
        for scalar in normalized.unicodeScalars where !Self.separators.contains(scalar) {
            result.unicodeScalars.append(scalar)
        }
        return result
    }

    /// The input split into normalized tokens on separator boundaries.
    /// Used for ``NgwordMatchingMode/wholeWord``.
    func tokens(_ input: String) -> [String] {
        base(input)
            .components(separatedBy: Self.separators)
            .filter { !$0.isEmpty }
    }

    private static func collapseRepeats(_ input: String) -> String {
        var result = ""
        result.reserveCapacity(input.count)
        var previous: Character?
        for character in input where character != previous {
            result.append(character)
            previous = character
        }
        return result
    }
}
