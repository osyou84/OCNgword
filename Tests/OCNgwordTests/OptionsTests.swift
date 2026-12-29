import XCTest
@testable import OCNgword

final class OptionsTests: XCTestCase {

    private func contains(
        _ text: String,
        _ locale: NgwordLocale = .english,
        _ change: (inout NgwordOptions) -> Void
    ) -> Bool {
        NgwordFilter(locales: [locale], options: options(change)).contains(text)
    }

    // MARK: - Presets

    func testPresets() {
        XCTAssertEqual(NgwordOptions.default, NgwordOptions())
        XCTAssertEqual(NgwordOptions.strict, options {
            $0.normalizeLeetspeak = true
            $0.collapseRepeats = true
            $0.foldHomoglyphs = true
        })
        XCTAssertEqual(NgwordOptions.lenient, options {
            $0.matchingMode = .wholeWord
            $0.minimumSeverity = .medium
        })
        XCTAssertEqual(NgwordOptions.exactMatch, options { $0.matchingMode = .exact })
        XCTAssertFalse(NgwordOptions.default.foldHomoglyphs)
    }

    func testLenientIgnoresMildWords() {
        let filter = NgwordFilter(locales: [.english], options: .lenient)
        XCTAssertTrue(filter.isAcceptable("you idiot"))
        XCTAssertFalse(filter.isAcceptable("fuck"))
    }

    // MARK: - Individual flags

    func testNormalizationFlagsOff() {
        XCTAssertFalse(contains("FUCK") { $0.caseInsensitive = false })
        XCTAssertFalse(contains("ＦＵＣＫ") { $0.normalizeWidth = false })
        XCTAssertFalse(contains("コロス", .japanese) { $0.foldKanaType = false })
        XCTAssertTrue(contains("ころす", .japanese) { $0.foldKanaType = false })
        XCTAssertFalse(contains("shít") { $0.ignoreDiacritics = false })
        XCTAssertFalse(contains("f.u.c.k") { $0.ignoreSeparators = false })
        XCTAssertTrue(contains("what the fuck") { $0.ignoreSeparators = false })
    }

    func testLeetspeakAlone() {
        XCTAssertTrue(contains("sh1t") { $0.normalizeLeetspeak = true })
        XCTAssertFalse(contains("shiiiit") { $0.normalizeLeetspeak = true })
    }

    func testCollapseAlone() {
        XCTAssertTrue(contains("shiiiit") { $0.collapseRepeats = true })
        XCTAssertFalse(contains("sh1t") { $0.collapseRepeats = true })
    }

    // MARK: - Severity & category filtering

    func testMinimumSeverityFiltersMildWords() {
        let filter = NgwordFilter(locales: [.english], options: options { $0.minimumSeverity = .high })
        XCTAssertTrue(filter.isAcceptable("idiot"))
        XCTAssertFalse(filter.isAcceptable("nigger"))
    }

    func testCategoryFiltering() {
        let filter = NgwordFilter(locales: [.english], options: options { $0.categories = [.discrimination] })
        XCTAssertTrue(filter.isAcceptable("fuck"))
        XCTAssertFalse(filter.isAcceptable("nigger"))
    }

    // MARK: - Duplicates

    func testMostSevereDuplicateWins() {
        let words = [entry("zz", .medium, category: .profanity), entry("zz", .high, category: .sexual)]

        let match = NgwordFilter(rawEntries: words).firstMatch(in: "zz")
        XCTAssertEqual(match?.severity, .high)
        XCTAssertEqual(match?.category, .sexual)

        let profanity = NgwordFilter(rawEntries: words, options: options { $0.categories = [.profanity] })
        XCTAssertEqual(profanity.firstMatch(in: "zz")?.severity, .medium)
    }

    func testDuplicateKeepsFirstPositionAndFirstOnTie() {
        let filter = NgwordFilter(rawEntries: [
            entry("aa", .low),
            entry("bb"),
            entry("AA", .high),
            entry("B.B", .high, category: .sexual),
        ])
        XCTAssertEqual(filter.wordCount, 2)
        XCTAssertEqual(filter.matches(in: "bb aa").map(\.word), ["AA", "bb"])
    }

    // MARK: - Additional words

    func testAdditionalWords() {
        let filter = NgwordFilter(locales: [.english], additionalWords: ["blockedbrand"])
        XCTAssertTrue(filter.contains("myblockedbrandname"))
        let match = filter.firstMatch(in: "blockedbrand")
        XCTAssertEqual(match?.word, "blockedbrand")
        XCTAssertNil(match?.locale)
    }

    func testAdditionalWordOverridesDictionaryWord() {
        let match = NgwordFilter(locales: [.english], additionalWords: ["idiot"]).firstMatch(in: "idiot")
        XCTAssertEqual(match?.severity, .high)
        XCTAssertEqual(match?.category, .insult)
        XCTAssertNil(match?.locale)
    }

    func testAdditionalWordsAreNotFiltered() {
        let filter = NgwordFilter(
            locales: [.english],
            options: options {
                $0.categories = [.violence]
                $0.minimumSeverity = .high
            },
            additionalWords: ["blockedbrand"]
        )
        XCTAssertTrue(filter.contains("blockedbrand"))
    }

    func testWordsThatNormalizeToNothingAreSkipped() {
        let filter = NgwordFilter(rawEntries: [], additionalWords: ["", " ", "*", "\u{200B}"])
        XCTAssertEqual(filter.wordCount, 0)
        XCTAssertTrue(filter.isAcceptable("anything *"))
    }
}
