import XCTest
@testable import OCNgword

final class NormalizerTests: XCTestCase {

    /// Returns scalars, because `String` equality would hide decomposed output.
    private func compact(_ text: String, _ options: NgwordOptions = .default) -> [Unicode.Scalar] {
        let normalizer = TextNormalizer(options: options)
        let runs = normalizer.runs(
            normalizer.units(Array(text)), variant: .separatorsFirst, splittingTokens: false
        )
        return runs.joined().map(\.scalar)
    }

    private func assertCompact(
        _ text: String,
        _ expected: String,
        _ options: NgwordOptions = .default,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(compact(text, options), Array(expected.unicodeScalars), file: file, line: line)
    }

    func testWidthCaseAndSeparators() {
        assertCompact("Ｆ.Ｕ！", "fu")
        assertCompact("バ カ", "ばか")
        assertCompact("ﾊﾞｶ", "ばか")
        assertCompact("ﾊﾟ", "ぱ")
    }

    func testKanaFoldingAndVoicing() {
        assertCompact("ラーメン", "らあめん")
        assertCompact("ガヽヾ", "がゝゞ")
    }

    func testProlongedSoundMarkBecomesThePrecedingVowel() {
        assertCompact("カーキークーケーコー", "かあきいくうけえこお")
        assertCompact("ガーピーヴーゼーボー", "があぴいゔうぜえぼお")
        assertCompact("ャーューョーァー", "ゃあゅうょおぁあ")
        assertCompact("ラーー", "らああ")
        assertCompact("ﾆｶﾞｰ", "にがあ")
        assertCompact("ニガ.ー", "にがあ")
        assertCompact("ニガ\u{200B}ー", "にがあ")
    }

    func testProlongedSoundMarkIsKeptWithoutAPrecedingVowel() {
        assertCompact("ー", "ー")
        assertCompact("aー", "aー")
        assertCompact("漢ー", "漢ー")
        assertCompact("ンー", "んー")
        assertCompact("ッー", "っー")
        assertCompact("ニガー", "ニガー", options { $0.foldKanaType = false })
        assertCompact("にがー", "にがー", options { $0.foldKanaType = false })
    }

    func testDiacritics() {
        assertCompact("ÉNCULÉ", "encule")
        assertCompact("f\u{0301}u", "fu")
    }

    func testTokens() {
        let normalizer = TextNormalizer(options: .default)
        let tokens = normalizer.runs(
            normalizer.units(Array("a, b  c\r\nd")), variant: .separatorsFirst, splittingTokens: true
        )
        XCTAssertEqual(
            tokens.map { String(String.UnicodeScalarView($0.map(\.scalar))) },
            ["a", "b", "c", "d"]
        )
    }

    func testControlWhitespaceStaysASeparator() {
        let filter = NgwordFilter(rawEntries: [entry("ab")], options: options { $0.matchingMode = .wholeWord })
        XCTAssertTrue(filter.contains("x\tab\ny"))
        XCTAssertTrue(filter.contains("x\u{0085}ab"))
    }

    /// Canonically equivalent input must match even without width folding.
    func testCanonicalCompositionWithoutWidthNormalization() {
        let filter = NgwordFilter(
            rawEntries: [entry("が"), entry("씨발"), entry("é")],
            options: options {
                $0.normalizeWidth = false
                $0.ignoreDiacritics = false
            }
        )
        XCTAssertTrue(filter.contains("か\u{3099}"))
        XCTAssertTrue(filter.contains("씨발".decomposedStringWithCanonicalMapping))
        XCTAssertTrue(filter.contains("e\u{0301}"))
    }

    func testCombiningMarkSeparatedByInvisibleCharacterIsReattached() {
        assertCompact("は\u{200B}\u{3099}か", "ばか")
        assertCompact("ﾊ\u{00AD}ﾞｶ", "ばか")
    }

    func testSeparatelyTypedHangulLettersAreComposed() {
        assertCompact("ㅅㅣ발", "시발")
        assertCompact("ㅅ\u{200B}ㅣ발", "시발")
        assertCompact("시ㄳ", "\u{C2DF}") // LV + compatibility final cluster
    }

    func testHangulCompositionKeepsCharacterRanges() {
        let units = TextNormalizer(options: .default).units(Array("ㅋㅋㅅㅣ"))
        XCTAssertEqual(units.map(\.start), [0, 1, 2])
        XCTAssertEqual(units.map(\.end), [1, 2, 4])
    }

    func testHomoglyphFolding() {
        assertCompact("fu\u{0441}k", "fuck", .strict)
        assertCompact("fu\u{0441}k", "fu\u{0441}k")
    }
}
