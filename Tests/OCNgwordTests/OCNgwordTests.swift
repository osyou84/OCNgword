import XCTest
@testable import OCNgword

final class OCNgwordTests: XCTestCase {

    // MARK: - Bundled dictionary loading

    func testDictionariesLoadForEveryLocale() {
        for locale in NgwordLocale.allCases {
            let entries = NgwordDictionary.entries(for: locale)
            XCTAssertFalse(entries.isEmpty, "No entries loaded for \(locale.rawValue)")
        }
    }

    func testFilterHasWords() {
        let filter = NgwordFilter(locales: [.english, .japanese])
        XCTAssertGreaterThan(filter.wordCount, 0)
    }

    // MARK: - Basic detection

    func testDetectsEnglishProfanity() {
        let filter = NgwordFilter(locales: [.english])
        XCTAssertTrue(filter.contains("what the fuck"))
        XCTAssertFalse(filter.isAcceptable("fuck"))
        XCTAssertTrue(filter.isAcceptable("a perfectly fine nickname"))
    }

    func testDetectsJapaneseProfanity() {
        let filter = NgwordFilter(locales: [.japanese])
        XCTAssertTrue(filter.contains("おまえはばかだ"))
        XCTAssertTrue(filter.isAcceptable("ふつうのなまえ"))
    }

    func testDetectsFrenchProfanity() {
        let filter = NgwordFilter(locales: [.french])
        XCTAssertTrue(filter.contains("quelle merde"))
        XCTAssertTrue(filter.contains("fils de pute"))
        XCTAssertTrue(filter.contains("encule")) // accents are ignored
    }

    func testFrenchDoesNotFlagCommonWords() {
        let filter = NgwordFilter(locales: [.french])
        for word in ["Peter", "Monique", "député", "culture", "contact", "computer", "communiquer", "pedestrian",
                     "une grosse pizza", "une grenouille", "heroine"] {
            XCTAssertTrue(filter.isAcceptable(word), word)
        }
    }

    // MARK: - Normalization

    func testFullWidthNormalization() {
        let filter = NgwordFilter(locales: [.english])
        // Full-width "ＦＵＣＫ" should collapse to "fuck".
        XCTAssertTrue(filter.contains("ＦＵＣＫ"))
    }

    func testKanaFolding() {
        let filter = NgwordFilter(locales: [.japanese])
        // "ばか" stored as hiragana; katakana "バカ" must match too.
        XCTAssertTrue(filter.contains("バカ"))
    }

    func testSeparatorEvasionIsCaught() {
        let filter = NgwordFilter(locales: [.english])
        XCTAssertTrue(filter.contains("f.u.c.k"))
        XCTAssertTrue(filter.contains("f u c k"))
    }

    func testLeetspeakStrictMode() {
        let lenient = NgwordFilter(locales: [.english], options: .default)
        let strict = NgwordFilter(locales: [.english], options: .strict)
        XCTAssertFalse(lenient.contains("fvck")) // 'v' is not folded
        XCTAssertTrue(strict.contains("sh1t"))    // 1 -> i
        XCTAssertTrue(strict.contains("shiiiit")) // repeats collapsed
    }

    // MARK: - Matching modes

    func testExactMode() {
        let filter = NgwordFilter(locales: [.english], options: .exactMatch)
        XCTAssertTrue(filter.contains("idiot"))
        // In exact mode, a banned word embedded in other text is NOT matched.
        XCTAssertFalse(filter.contains("you idiot over there"))
    }

    func testContainsMode() {
        let filter = NgwordFilter(locales: [.english], options: .default)
        XCTAssertTrue(filter.contains("you idiot over there"))
    }

    func testWholeWordMode() {
        var options = NgwordOptions.lenient
        options.minimumSeverity = .low
        let filter = NgwordFilter(locales: [.english], options: options)
        XCTAssertTrue(filter.contains("you are an idiot"))
    }

    // MARK: - Allowlist (false-positive protection)

    func testAllowlistPreventsSubstringFalsePositive() {
        // "cunt" is a banned substring inside "Scunthorpe".
        let base = NgwordFilter(locales: [.english])
        XCTAssertTrue(base.contains("Scunthorpe"))

        let allowed = NgwordFilter(locales: [.english], allowlist: ["Scunthorpe"])
        XCTAssertFalse(allowed.contains("Scunthorpe"))
    }

    // MARK: - Severity & category filtering

    func testMinimumSeverityFiltersMildWords() {
        var options = NgwordOptions.default
        options.minimumSeverity = .high
        let filter = NgwordFilter(locales: [.english], options: options)
        // "idiot" is a low-severity insult, so it should pass at high threshold.
        XCTAssertTrue(filter.isAcceptable("idiot"))
        // Slurs are high severity and still blocked.
        XCTAssertFalse(filter.isAcceptable("nigger"))
    }

    func testCategoryFiltering() {
        var options = NgwordOptions.default
        options.categories = [.discrimination]
        let filter = NgwordFilter(locales: [.english], options: options)
        XCTAssertTrue(filter.isAcceptable("fuck"))      // profanity ignored
        XCTAssertFalse(filter.isAcceptable("nigger"))   // discrimination blocked
    }

    // MARK: - Additional words

    func testAdditionalWords() {
        let filter = NgwordFilter(
            locales: [.english],
            additionalWords: ["blockedbrand"]
        )
        XCTAssertTrue(filter.contains("myblockedbrandname"))
        let match = filter.firstMatch(in: "blockedbrand")
        XCTAssertEqual(match?.word, "blockedbrand")
        XCTAssertNil(match?.locale) // custom words have no locale
    }

    // MARK: - Validation & sanitization

    func testValidateReturnsMatches() {
        let filter = NgwordFilter(locales: [.english])
        let result = filter.validate("you idiot")
        XCTAssertFalse(result.isValid)
        XCTAssertFalse(result.matches.isEmpty)
        XCTAssertNotNil(result.highestSeverity)
    }

    func testSanitizedMasksWords() {
        let filter = NgwordFilter(locales: [.english])
        let output = filter.sanitized("you idiot")
        XCTAssertEqual(output, "you *****")
        XCTAssertFalse(filter.contains(output))
    }

    // MARK: - Locale resolution

    func testLocaleResolution() {
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "ja-JP"), .japanese)
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "en_US"), .english)
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "zh-Hant-TW"), .traditionalChinese)
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "zh-CN"), .simplifiedChinese)
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "ko"), .korean)
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "fr-FR"), .french)
        XCTAssertEqual(NgwordLocale.resolve(languageCode: "fr_CA"), .french)
        XCTAssertNil(NgwordLocale.resolve(languageCode: "de"))
    }

    // MARK: - Empty / clean input

    func testCleanInput() {
        let filter = NgwordFilter()
        XCTAssertTrue(filter.isAcceptable(""))
        XCTAssertTrue(filter.isAcceptable("Alice"))
        XCTAssertTrue(filter.matches(in: "Bob").isEmpty)
    }
}
