import Foundation

/// On-disk schema for a bundled dictionary file (`ngwords-<locale>.json`).
///
/// Words are grouped so a whole list can share one category / severity,
/// keeping the JSON compact and easy to audit.
struct NgwordDictionaryFile: Codable {
    let locale: String
    let version: Int
    let groups: [Group]

    struct Group: Codable {
        let category: NgwordCategory
        let severity: NgwordSeverity
        let words: [String]
    }
}

/// A flattened dictionary entry as loaded from disk (not yet normalized).
struct RawNgwordEntry: Sendable, Hashable {
    let word: String
    let category: NgwordCategory
    let severity: NgwordSeverity
    let locale: NgwordLocale
}

/// Loads and caches the bundled JSON dictionaries.
enum NgwordDictionary {

    private static let lock = NSLock()
    private static var cache: [NgwordLocale: [RawNgwordEntry]] = [:]

    /// Returns every entry for `locale`, loading and caching on first use.
    /// Returns an empty array (rather than crashing) if the resource is missing.
    static func entries(for locale: NgwordLocale) -> [RawNgwordEntry] {
        lock.lock()
        defer { lock.unlock() }

        if let cached = cache[locale] { return cached }

        let loaded = load(locale)
        cache[locale] = loaded
        return loaded
    }

    private static func load(_ locale: NgwordLocale) -> [RawNgwordEntry] {
        guard
            let url = Bundle.module.url(forResource: locale.resourceName, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let file = try? JSONDecoder().decode(NgwordDictionaryFile.self, from: data)
        else {
            return []
        }

        return file.groups.flatMap { group in
            group.words.map { word in
                RawNgwordEntry(
                    word: word,
                    category: group.category,
                    severity: group.severity,
                    locale: locale
                )
            }
        }
    }
}
