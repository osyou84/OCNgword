import XCTest
@testable import OCNgword

final class LocaleTests: XCTestCase {

    func testLocaleResolution() {
        let expected: [(String, NgwordLocale?)] = [
            ("ja-JP", .japanese), ("JA", .japanese),
            ("en_US", .english),
            ("ko", .korean), ("ko-KR", .korean),
            ("fr-FR", .french), ("fr_CA", .french),
            ("zh", .simplifiedChinese), ("zh-CN", .simplifiedChinese),
            ("zh-TW", .traditionalChinese), ("zh-HK", .traditionalChinese), ("zh_MO", .traditionalChinese),
            ("zh-Hant-TW", .traditionalChinese), ("zh-Hant-CN", .traditionalChinese),
            ("zh-Hans-CN", .simplifiedChinese), ("zh-Hans-HK", .simplifiedChinese),
            ("zh-Hans-TW", .simplifiedChinese), ("zh-Hans-MO", .simplifiedChinese),
            ("de", nil), ("", nil), ("kok", nil), ("frr", nil), ("jam", nil),
        ]
        for (code, locale) in expected {
            XCTAssertEqual(NgwordLocale.resolve(languageCode: code), locale, code)
        }
    }

    func testPreferredFromLanguageCodes() {
        XCTAssertEqual(NgwordLocale.preferred(from: ["ja-JP", "de", "en-US", "ja"]), [.japanese, .english])
        XCTAssertEqual(NgwordLocale.preferred(from: ["de"]), [.english])
        XCTAssertEqual(NgwordLocale.preferred(from: []), [.english])
    }

    func testPreferredIsNeverEmpty() {
        XCTAssertFalse(NgwordLocale.preferred().isEmpty)
    }
}
