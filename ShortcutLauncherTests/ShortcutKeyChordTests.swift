import XCTest
@testable import ShortcutLauncher

final class ShortcutKeyChordTests: XCTestCase {
    func test_parses_modifier_synonyms() throws {
        let chord = try ShortcutKeyChord.parse("shift + cmd + 4")
        XCTAssertEqual(chord.displayString, "⇧⌘4")
    }

    func test_accepts_escape_and_option_synonyms() throws {
        let chord = try ShortcutKeyChord.parse("opt+esc")
        XCTAssertEqual(chord.displayString, "⌥⎋")
    }

    func test_accepts_control_and_return_synonyms() throws {
        let chord = try ShortcutKeyChord.parse("ctrl+enter")
        XCTAssertEqual(chord.displayString, "⌃↩")
    }

    func test_parses_punctuation_key_names() throws {
        let chord = try ShortcutKeyChord.parse("Command+Comma")
        XCTAssertEqual(chord.displayString, "⌘,")
    }

    func test_rejects_unknown_terminal_key() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+Banana"))
    }
}
