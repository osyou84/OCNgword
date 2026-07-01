import Foundation

/// Broad classification of why a word is disallowed.
///
/// Categories let callers tune the filter (e.g. block everything for a
/// children's app, but only high-severity slurs for an adult community).
public enum NgwordCategory: String, Codable, CaseIterable, Sendable {
    /// General swearing / vulgar language ("fuck", "くそ", "shit").
    case profanity
    /// Sexual or pornographic terms.
    case sexual
    /// Slurs and hate speech targeting a protected attribute
    /// (race, ethnicity, religion, gender, sexuality, disability).
    case discrimination
    /// Violent, threatening or self-harm related terms.
    case violence
    /// Illegal activity: drugs, crime, weapons.
    case illegal
    /// Personal insults / harassment that are not necessarily profane.
    case insult
}

/// How severe a match is. Callers can require a minimum severity so that
/// mild words are ignored while serious ones are always blocked.
public enum NgwordSeverity: Int, Codable, Comparable, CaseIterable, Sendable {
    /// Mild — borderline or context dependent.
    case low = 0
    /// Clearly inappropriate for most contexts.
    case medium = 1
    /// Always unacceptable (slurs, explicit sexual content, threats).
    case high = 2

    public static func < (lhs: NgwordSeverity, rhs: NgwordSeverity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
