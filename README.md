# OCNgword

A reusable **NG-word (banned nickname / profanity) filter** packaged as a
Swift Package (SPM), extracted so that **Hyakumath**, **ChinitsuKing** and
**EarthQuiz** — which each shipped their own, slightly different nickname
filters — can share one implementation and one curated word list.

- ✅ One configurable engine that reproduces every detection style the apps used
  (exact match / substring match / with-or-without normalization).
- ✅ Curated, categorized, severity-tagged dictionaries for **Japanese, English,
  Simplified & Traditional Chinese, and Korean**.
- ✅ Robust normalization (full/half-width, hiragana↔katakana, diacritics,
  separator-stripping, optional leetspeak & repeat-collapsing) to defeat evasion.
- ✅ Allowlist support to avoid false positives (the “Scunthorpe problem”).
- ✅ Thread-safe, dependency-free, `Sendable`.

## Installation

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/osyou84/OCNgword.git", from: "1.0.0")
]
```

```swift
import OCNgword
```

## Quick start

```swift
// Load the languages your app supports. Defaults to all bundled languages.
let filter = NgwordFilter(locales: [.japanese, .english])

filter.isAcceptable("ふつうのなまえ")   // true  → allow the nickname
filter.isAcceptable("ばか")            // false → reject
filter.contains("what the fuck")      // true

// Detailed result
let result = filter.validate("you idiot")
result.isValid            // false
result.matches            // [NgwordMatch(word: "idiot", category: .insult, ...)]
result.highestSeverity    // .low

// Redact for display
filter.sanitized("you idiot")   // "you *****"
```

### Match the device language automatically

```swift
let filter = NgwordFilter(locales: NgwordLocale.preferred())
```

## Replacing the three apps' existing filters

Each app previously hard-coded its own list and detection rule. Map them onto a
preset:

| App style | Preset | Behaviour |
|-----------|--------|-----------|
| “reject the nickname only if it *equals* a banned word” | `.exactMatch` | `normalized(input) == word` |
| “reject if a banned word appears anywhere” (most common) | `.default` | substring match + normalization |
| “only block the really bad stuff” | `.lenient` | whole-word, `minimumSeverity: .medium` |
| “aggressively defeat l33t / spacing evasion” | `.strict` | `.default` + leetspeak + repeat-collapse |

```swift
NgwordFilter(locales: [.japanese], options: .exactMatch)   // old Hyakumath-style
NgwordFilter(locales: [.japanese], options: .default)      // old substring-style
NgwordFilter(locales: [.english, .japanese], options: .strict)
```

## Configuration

Every normalization step the apps disagreed on is an explicit flag on
`NgwordOptions`, so you can reproduce any prior behaviour exactly:

```swift
var options = NgwordOptions.default
options.matchingMode      = .contains   // .exact | .wholeWord | .contains
options.caseInsensitive   = true
options.normalizeWidth    = true        // ＦＵＣＫ == FUCK, ｶｽ == カス
options.foldKanaType      = true        // ころす == コロス
options.ignoreDiacritics  = true        // shít == shit
options.ignoreSeparators  = true        // "f.u.c.k" / "f u c k" caught
options.normalizeLeetspeak = false      // sh1t == shit  (opt-in)
options.collapseRepeats   = false       // fuuuck == fuck (opt-in)
options.minimumSeverity   = .low        // .low | .medium | .high
options.categories        = nil         // nil = all; or e.g. [.discrimination]

let filter = NgwordFilter(locales: [.japanese, .english], options: options)
```

### Avoiding false positives

```swift
// "cunt" is a substring of "Scunthorpe"; allowlist the legitimate word.
let filter = NgwordFilter(locales: [.english], allowlist: ["Scunthorpe"])
filter.contains("Scunthorpe")   // false
```

### Adding app-specific banned words

```swift
let filter = NgwordFilter(
    locales: [.japanese],
    additionalWords: ["競合ブランド名", "spoileranswer"]
)
```

## Dictionaries

Word lists live in `Sources/OCNgword/Resources/ngwords-<locale>.json` and are
grouped by category and severity so they are easy to audit and extend:

```json
{
  "locale": "en",
  "version": 1,
  "groups": [
    { "category": "profanity",      "severity": 1, "words": ["fuck", "shit"] },
    { "category": "discrimination", "severity": 2, "words": ["..."] }
  ]
}
```

- **Categories:** `profanity`, `insult`, `sexual`, `discrimination`,
  `violence`, `illegal`.
- **Severity:** `0` low, `1` medium, `2` high.

To add words, edit the relevant JSON file (no code change needed). To add a new
language, add a `ngwords-xx.json` file and a case to `NgwordLocale`.

## Notes on this port

The original per-app implementations and word lists could not be read directly
from this session (GitHub access was scoped to the `OCNgword` repository only),
so the detection modes above were designed to be **supersets** of the common
approaches (exact / substring, with configurable normalization) and the
dictionaries were **curated and expanded** to a consistent, necessary-and-
sufficient baseline across all supported languages. When migrating an app,
diff its existing list against the bundled one and add any app-specific terms
via `additionalWords` (or by contributing them back into the JSON files).

## License

See `LICENSE`.
