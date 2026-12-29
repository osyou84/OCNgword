import XCTest
@testable import OCNgword

final class DictionaryTests: XCTestCase {

    private let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("../../Sources/OCNgword/Resources")
        .standardized

    private func file(for locale: NgwordLocale) throws -> NgwordDictionaryFile {
        let url = resources.appendingPathComponent("\(locale.resourceName).json")
        return try JSONDecoder().decode(NgwordDictionaryFile.self, from: Data(contentsOf: url))
    }

    func testDictionariesLoadForEveryLocale() throws {
        for locale in NgwordLocale.allCases {
            let entries = NgwordDictionary.entries(for: locale)
            XCTAssertFalse(entries.isEmpty, locale.rawValue)
            XCTAssertEqual(entries.count, try file(for: locale).groups.flatMap(\.words).count)
            XCTAssertTrue(entries.allSatisfy { $0.locale == locale })
        }
    }

    func testFilterHasWords() {
        XCTAssertGreaterThan(NgwordFilter(locales: [.english, .japanese]).wordCount, 0)
    }

    func testEveryResourceHasALocale() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: resources.path)
        XCTAssertEqual(
            Set(names.filter { $0.hasSuffix(".json") }),
            Set(NgwordLocale.allCases.map { "\($0.resourceName).json" })
        )
    }

    func testFileContentsAreConsistent() throws {
        for locale in NgwordLocale.allCases {
            let file = try file(for: locale)
            XCTAssertEqual(file.locale, locale.rawValue)
            XCTAssertEqual(file.version, 1)
            for group in file.groups {
                XCTAssertEqual(
                    Set(group.words).count, group.words.count,
                    "duplicate in \(locale.rawValue) \(group.category)"
                )
            }
        }
    }

    func testEveryWordSurvivesNormalization() throws {
        for custom in [NgwordOptions.default, .strict] {
            for locale in NgwordLocale.allCases {
                for word in try file(for: locale).groups.flatMap(\.words) {
                    let filter = NgwordFilter(rawEntries: [entry(word)], options: custom)
                    XCTAssertEqual(filter.wordCount, 1, "\(locale.rawValue): \(word)")
                    XCTAssertTrue(filter.contains(word), "\(locale.rawValue): \(word)")
                }
            }
        }
    }
}
