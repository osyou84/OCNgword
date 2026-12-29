import XCTest
@testable import OCNgword

final class MatchingTests: XCTestCase {

    // MARK: - Languages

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

    func testDetectsSimplifiedChinese() {
        let filter = NgwordFilter(locales: [.simplifiedChinese])
        for text in ["你是傻逼", "傻 逼", "ＴＭＤ"] {
            XCTAssertEqual(filter.firstMatch(in: text)?.locale, .simplifiedChinese, text)
        }
        XCTAssertTrue(filter.isAcceptable("你好朋友"))
        XCTAssertTrue(filter.isAcceptable("廢物")) // no script conversion
    }

    func testDetectsTraditionalChinese() {
        let filter = NgwordFilter(locales: [.traditionalChinese])
        XCTAssertEqual(filter.firstMatch(in: "你這個廢物")?.locale, .traditionalChinese)
        XCTAssertTrue(filter.isAcceptable("你好朋友"))
    }

    func testDetectsKorean() {
        let filter = NgwordFilter(locales: [.korean])
        for text in ["이 씨발", "씨 발", "씨발".decomposedStringWithCanonicalMapping,
                     "ㅅㅂ", "ㅄ", "ㅅㅂ놈", "ㅋㅋㅅㅂ", "ㅈㄴ 짜증", "ㅅㅣ발"] {
            XCTAssertTrue(filter.contains(text), text)
        }
        XCTAssertTrue(filter.isAcceptable("안녕하세요"))
    }

    // MARK: - Prolonged sound mark

    func testProlongedSoundMarkSpellings() {
        let filter = NgwordFilter(locales: [.japanese])
        for text in ["ニガー", "ニガア", "にがー", "ﾆｶﾞｰ", "ニガ.ー", "ニガ\u{200D}ー", "ぬうど", "おなにい"] {
            XCTAssertTrue(filter.contains(text), text)
        }
    }

    // MARK: - False positives

    /// Short words that are part of many innocent ones are not bundled.
    func testCommonWordsAreAcceptedByTheDefaultFilter() {
        let filter = NgwordFilter()
        let words = [
            "Smith", "sunshine", "Japan", "class", "therapist", "grape", "skill", "method", "crisis",
            "document", "teaching", "closer", "husband", "Egypt", "spicy", "raccoon", "button",
            "peacock", "analysis", "Pakistan", "seaweed", "flame",
            "はしる", "おしえて", "みえた", "せいこう", "きもち", "なごみ", "たのしんで", "タイマー",
            "ゲスト", "はくちょう", "しゃぶしゃぶ", "いきがい",
            "体操", "可靠", "幹部",
            "자원봉사", "보호구역", "보지 않다",
        ]
        for word in words {
            XCTAssertEqual(filter.matches(in: word).map(\.word), [], word)
        }
    }

    func testLongerWordsAreStillDetected() {
        let filter = NgwordFilter()
        for word in ["asshole", "cumshot", "killyourself", "methamphetamine", "gang rape", "rape you",
                     "kill you", "死んで", "大麻", "白痴", "テロリスト", "シャブ中", "我操", "操你", "幹你",
                     "滚蛋", "靠北", "자위행위"] {
            XCTAssertTrue(filter.contains(word), word)
        }
    }

    // MARK: - Evasion

    func testFullWidthNormalization() {
        XCTAssertTrue(NgwordFilter(locales: [.english]).contains("ＦＵＣＫ"))
    }

    func testKanaFolding() {
        XCTAssertTrue(NgwordFilter(locales: [.japanese]).contains("バカ"))
    }

    func testSeparatorEvasionIsCaught() {
        let filter = NgwordFilter(locales: [.english])
        XCTAssertTrue(filter.contains("f.u.c.k"))
        XCTAssertTrue(filter.contains("f u c k"))
    }

    func testInvisibleCharactersAreIgnored() {
        let filter = NgwordFilter(locales: [.english, .japanese])
        for invisible in invisibleCharacters {
            let scalar = invisible.unicodeScalars.first!.value
            XCTAssertTrue(filter.contains("fu\(invisible)ck"), String(scalar, radix: 16))
            XCTAssertTrue(filter.contains("ば\(invisible)か"), String(scalar, radix: 16))
        }
    }

    func testHomoglyphEvasion() {
        XCTAssertTrue(NgwordFilter(locales: [.english], options: .strict).contains("fu\u{0441}k"))
        XCTAssertFalse(NgwordFilter(locales: [.english]).contains("fu\u{0441}k"))
    }

    func testHomoglyphFoldingAppliesToDictionaryWords() {
        let filter = NgwordFilter(rawEntries: [entry("\u{0430}bc")], options: .strict)
        XCTAssertTrue(filter.contains("abc"))
    }

    func testLeetspeakStrictMode() {
        let normal = NgwordFilter(locales: [.english])
        let strict = NgwordFilter(locales: [.english], options: .strict)
        XCTAssertFalse(normal.contains("fvck")) // 'v' is not folded
        XCTAssertTrue(strict.contains("sh1t"))    // 1 -> i
        XCTAssertTrue(strict.contains("shiiiit")) // repeats collapsed
    }

    func testLeetSymbolsAsSeparatorsAndAsLetters() {
        let strict = NgwordFilter(locales: [.english], options: .strict)
        for text in ["f!u!c!k", "sh1t", "fuck!", "sh!t"] {
            XCTAssertTrue(strict.contains(text), text)
        }
        for mode in [NgwordMatchingMode.exact, .wholeWord] {
            var custom = NgwordOptions.strict
            custom.matchingMode = mode
            let filter = NgwordFilter(locales: [.english], options: custom)
            for text in ["sh1t", "fuck!", "sh!t"] {
                XCTAssertTrue(filter.contains(text), "\(mode) \(text)")
            }
        }
        var exact = NgwordOptions.strict
        exact.matchingMode = .exact
        XCTAssertTrue(NgwordFilter(locales: [.english], options: exact).contains("f!u!c!k"))
    }

    func testRepeatCollapsing() {
        let filter = NgwordFilter(locales: [.english], options: .strict)
        for text in ["shiiiit", "fu.uck", "s h i i t", "xxx", "xxxx"] {
            XCTAssertTrue(filter.contains(text), text)
        }
        for text in ["Alex", "Bob", "xx"] {
            XCTAssertTrue(filter.isAcceptable(text), text)
        }
        let chinese = NgwordFilter(locales: [.simplifiedChinese], options: .strict)
        XCTAssertTrue(chinese.isAcceptable("鸡蛋"))
        XCTAssertTrue(chinese.contains("鸡鸡鸡"))
    }

    // MARK: - Matching modes

    func testExactMode() {
        let filter = NgwordFilter(locales: [.english], options: .exactMatch)
        XCTAssertTrue(filter.contains("idiot"))
        XCTAssertTrue(filter.contains("i.d.i.o.t"))
        XCTAssertFalse(filter.contains("you idiot over there"))
    }

    func testContainsMode() {
        XCTAssertTrue(NgwordFilter(locales: [.english]).contains("you idiot over there"))
    }

    func testWholeWordMode() {
        var custom = NgwordOptions.lenient
        custom.minimumSeverity = .low
        let filter = NgwordFilter(locales: [.english], options: custom)
        XCTAssertTrue(filter.contains("you are an idiot"))

        let embedded = NgwordFilter(rawEntries: [entry("ass")], options: custom)
        XCTAssertTrue(embedded.isAcceptable("class"))
        XCTAssertTrue(embedded.contains("big ass"))
    }

    func testWholeWordNeverSpansTokens() {
        let filter = NgwordFilter(
            rawEntries: [entry("ab")], options: options { $0.matchingMode = .wholeWord }
        )
        XCTAssertFalse(filter.contains("a b"))
        let french = NgwordFilter(locales: [.french], options: options { $0.matchingMode = .wholeWord })
        XCTAssertFalse(french.contains("fils de pute"))
    }

    // MARK: - Results

    func testOverlappingWordsAreAllReported() {
        let filter = NgwordFilter(rawEntries: [entry("傻逼"), entry("逼")])
        XCTAssertEqual(filter.matches(in: "傻逼").map(\.word), ["傻逼", "逼"])
    }

    func testMatchesFollowRegistrationOrderWithoutDuplicates() {
        let english = NgwordFilter(locales: [.english])
        XCTAssertEqual(english.firstMatch(in: "idiot fuck")?.word, "fuck")
        XCTAssertEqual(english.matches(in: "idiot fuck idiot").map(\.word), ["fuck", "idiot"])

        let custom = NgwordFilter(locales: [.english], additionalWords: ["zzz"])
        XCTAssertEqual(custom.matches(in: "fuck zzz").map(\.word), ["zzz", "fuck"])

        XCTAssertEqual(NgwordFilter(locales: [.japanese]).matches(in: "ばかバカ").map(\.word), ["ばか"])
    }

    func testValidateReturnsMatches() {
        let result = NgwordFilter(locales: [.english]).validate("you idiot")
        XCTAssertFalse(result.isValid)
        XCTAssertFalse(result.matches.isEmpty)
        XCTAssertEqual(result.highestSeverity, .low)
    }

    func testCleanInput() {
        let filter = NgwordFilter()
        XCTAssertTrue(filter.isAcceptable(""))
        XCTAssertTrue(filter.isAcceptable("!!! \u{200B}"))
        XCTAssertTrue(filter.isAcceptable("Alice"))
        XCTAssertTrue(filter.matches(in: "Bob").isEmpty)
    }

    func testSeverityOrdering() {
        XCTAssertLessThan(NgwordSeverity.low, .medium)
        XCTAssertLessThan(NgwordSeverity.medium, .high)
        XCTAssertNil(NgwordValidationResult(isValid: true, matches: []).highestSeverity)
    }

    // MARK: - Allowlist

    func testAllowlistPreventsSubstringFalsePositive() {
        XCTAssertTrue(NgwordFilter(locales: [.english]).contains("Scunthorpe"))
        let allowed = NgwordFilter(locales: [.english], allowlist: ["Scunthorpe"])
        XCTAssertFalse(allowed.contains("Scunthorpe"))
        XCTAssertEqual(allowed.matches(in: "Scunthorpe cunt").map(\.word), ["cunt"])
    }

    func testAllowlistOnlyExcludesMatchesInsideIt() {
        let filter = NgwordFilter(locales: [.english], allowlist: ["push"])
        XCTAssertEqual(filter.matches(in: "pushit").map(\.word), ["shit"])
    }

    func testAllowlistOrderDoesNotMatter() {
        for allowlist in [["Scunthorpe", "horp"], ["horp", "Scunthorpe"]] {
            let filter = NgwordFilter(locales: [.english], allowlist: allowlist)
            XCTAssertTrue(filter.isAcceptable("Scunthorpe"), "\(allowlist)")
        }
    }

    func testOverlappingAllowedRangesAreNotJoined() {
        let filter = NgwordFilter(rawEntries: [entry("abcd")], allowlist: ["abc", "bcd"])
        XCTAssertTrue(filter.contains("abcd"))
    }

    func testAllowlistInExactAndWholeWordModes() {
        let exact = NgwordFilter(locales: [.english], options: .exactMatch, allowlist: ["idiot"])
        XCTAssertFalse(exact.contains("idiot"))
        let wholeWord = NgwordFilter(
            locales: [.english],
            options: options { $0.matchingMode = .wholeWord },
            allowlist: ["idiot"]
        )
        XCTAssertFalse(wholeWord.contains("you idiot"))
    }

    // MARK: - Long input

    func testLongInputCompletes() {
        let text = String(repeating: "ass ", count: 25_000)
        for custom in [NgwordOptions.default, .strict, .lenient] {
            let filter = NgwordFilter(rawEntries: [entry("ass", .medium)], options: custom, allowlist: ["class"])
            XCTAssertEqual(filter.matches(in: text).first?.word, "ass")
        }
        XCTAssertEqual(
            NgwordFilter(rawEntries: [entry("ass")]).sanitized(text),
            String(repeating: "*** ", count: 25_000)
        )
    }
}
