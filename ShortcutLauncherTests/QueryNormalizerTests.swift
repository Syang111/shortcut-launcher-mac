import XCTest
@testable import ShortcutLauncher

final class QueryNormalizerTests: XCTestCase {
    func test_normalizes_full_width_and_punctuation() {
        XCTAssertEqual(QueryNormalizer.normalize("Ｃｍｄ+C"), "cmd c")
    }

    func test_normalizes_glyph_chord_query() {
        XCTAssertEqual(QueryNormalizer.normalize("⌘c"), "command c")
    }

    func test_normalizes_repeated_punctuation_to_single_spaces() {
        XCTAssertEqual(QueryNormalizer.normalize("screen___capture//tool"), "screen capture tool")
    }

    func test_preserves_hanzi_while_normalizing_separators() {
        XCTAssertEqual(QueryNormalizer.normalize("截图 / Screen-Capture"), "截图 screen capture")
    }

    func test_builds_shortcut_aliases() throws {
        let record = ShortcutRecord(
            id: "finder.copy",
            app: "Finder",
            bundleID: "com.apple.finder",
            action: "Copy",
            shortcut: "Command+C",
            tokens: ["copy item", "screen capture", "复制"],
            category: nil,
            source: .builtin
        )

        let aliases = try ShortcutAliasBuilder.aliases(for: record)

        XCTAssertTrue(aliases.contains("finder"))
        XCTAssertTrue(aliases.contains("copy"))
        XCTAssertTrue(aliases.contains("copy item"))
        XCTAssertTrue(aliases.contains("screen capture"))
        XCTAssertTrue(aliases.contains("screen"))
        XCTAssertTrue(aliases.contains("capture"))
        XCTAssertTrue(aliases.contains("复制"))
        XCTAssertTrue(aliases.contains("command c"))
        XCTAssertTrue(aliases.contains("cmd c"))
        XCTAssertTrue(aliases.contains("⌘c"))
        XCTAssertTrue(aliases.contains("command+c"))
    }
}
