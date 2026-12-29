import XCTest
@testable import OCNgword

final class SanitizeTests: XCTestCase {

    private let english = NgwordFilter(locales: [.english])

    func testSanitizedMasksWords() {
        let output = english.sanitized("you idiot")
        XCTAssertEqual(output, "you *****")
        XCTAssertFalse(english.contains(output))
    }

    func testCustomMaskAndCleanText() {
        XCTAssertEqual(english.sanitized("you idiot", mask: "●"), "you ●●●●●")
        XCTAssertEqual(english.sanitized("hello"), "hello")
        XCTAssertEqual(english.sanitized(""), "")
    }

    func testMasksSpellingVariants() {
        XCTAssertEqual(english.sanitized("ＦＵＣＫ"), "****")
        XCTAssertEqual(english.sanitized("f.u.c.k"), "*******")
        XCTAssertEqual(english.sanitized("fu\u{200B}ck"), "*****")
    }

    func testMasksUnionOfOverlappingWords() {
        XCTAssertEqual(english.sanitized("fucking"), "*******")
    }

    func testMasksKanaVariants() {
        let japanese = NgwordFilter(locales: [.japanese])
        XCTAssertEqual(japanese.sanitized("バカ"), "**")
        XCTAssertEqual(japanese.sanitized("ﾊﾞｶ"), "**")
        XCTAssertEqual(japanese.sanitized("ばかとバカ"), "**と**")
    }

    func testMasksProlongedSoundMarkSpellings() {
        let japanese = NgwordFilter(locales: [.japanese])
        for text in ["ニガー", "ニガア", "ﾆｶﾞｰ"] {
            XCTAssertEqual(japanese.sanitized(text), "***", text)
        }
        XCTAssertEqual(japanese.sanitized("ニガ.ー"), "****")
    }

    func testMasksOnlyTheMatchedHangulCharacters() {
        XCTAssertEqual(NgwordFilter(locales: [.korean]).sanitized("ㅋㅋㅋㅅㅂ"), "ㅋㅋㅋ**")
    }

    func testMasksEvasionInStrictMode() {
        let strict = NgwordFilter(locales: [.english], options: .strict)
        XCTAssertEqual(strict.sanitized("sh!t"), "****")
        XCTAssertEqual(strict.sanitized("fuck!"), "****!")
        XCTAssertEqual(strict.sanitized("shiiiit"), "*******")
    }

    func testRespectsModeOptionsAndAllowlist() {
        let wholeWord = NgwordFilter(rawEntries: [entry("ass")], options: .lenient)
        XCTAssertEqual(wholeWord.sanitized("class ass"), "class ***")

        let highOnly = NgwordFilter(locales: [.english], options: options { $0.minimumSeverity = .high })
        XCTAssertEqual(highOnly.sanitized("idiot"), "idiot")

        let allowed = NgwordFilter(locales: [.english], allowlist: ["Scunthorpe"])
        XCTAssertEqual(allowed.sanitized("Scunthorpe cunt"), "Scunthorpe ****")
    }

    // MARK: - The mask matching a banned word must not loop forever

    func testMaskThatRecreatesTheWordTerminates() {
        XCTAssertEqual(english.sanitized("xxx", mask: "x"), "xxx")
        let chinese = NgwordFilter(locales: [.simplifiedChinese])
        XCTAssertEqual(chinese.sanitized("鸡鸡", mask: "鸡"), "鸡鸡")
    }

    func testBannedMaskCharacterTerminates() {
        let filter = NgwordFilter(
            locales: [.english],
            options: options { $0.ignoreSeparators = false },
            additionalWords: ["*"]
        )
        XCTAssertEqual(filter.sanitized("a*b"), "a*b")
    }
}
