@testable import OCNgword

/// Zero-width / control characters that must never hide a banned word.
let invisibleCharacters = ["\u{00AD}", "\u{200B}", "\u{200C}", "\u{200D}", "\u{202E}", "\u{2060}", "\u{FEFF}"]

func entry(
    _ word: String,
    _ severity: NgwordSeverity = .high,
    category: NgwordCategory = .insult
) -> RawNgwordEntry {
    RawNgwordEntry(word: word, category: category, severity: severity, locale: .english)
}

func options(_ change: (inout NgwordOptions) -> Void) -> NgwordOptions {
    var options = NgwordOptions.default
    change(&options)
    return options
}
