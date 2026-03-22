import XCTest
@testable import ShortcutLauncher

final class ShortcutKeyChordTests: XCTestCase {
    func test_parses_modifier_synonyms() throws {
        let chord = try ShortcutKeyChord.parse("shift + cmd + 4")
        XCTAssertEqual(chord.displayString, "⇧⌘4")
    }

    func test_parses_terminal_synonyms() throws {
        let cases = [
            ("opt+esc", "⌥⎋"),
            ("ctrl+enter", "⌃↩"),
            ("Command+del", "⌘⌫")
        ]

        for (raw, expected) in cases {
            let chord = try ShortcutKeyChord.parse(raw)
            XCTAssertEqual(chord.displayString, expected, "Failed for \(raw)")
        }
    }

    func test_parses_punctuation_key_names() throws {
        let cases = [
            ("Command+Comma", "⌘,"),
            ("Command+LeftBracket", "⌘["),
            ("Command+RightBracket", "⌘]"),
            ("Command+Minus", "⌘-"),
            ("Command+Equal", "⌘=")
        ]

        for (raw, expected) in cases {
            let chord = try ShortcutKeyChord.parse(raw)
            XCTAssertEqual(chord.displayString, expected, "Failed for \(raw)")
        }
    }

    func test_rejects_unknown_terminal_key() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+Banana"))
    }

    func test_rejects_multiple_terminal_keys() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+A+B"))
    }

    func test_rejects_non_ascii_letter_that_expands_on_uppercase() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+ß"))
    }

    func test_rejects_combining_character_letter_key() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+e\u{301}"))
    }

    func test_normalizes_modifier_order() throws {
        let chord = try ShortcutKeyChord.parse("Command+Shift+Control+Option+A")
        XCTAssertEqual(chord.displayString, "⌃⌥⇧⌘A")
    }

    func test_parses_arrow_keys() throws {
        let chord = try ShortcutKeyChord.parse("Command+Left")
        XCTAssertEqual(chord.displayString, "⌘←")
    }

    func test_parses_function_keys() throws {
        let chord = try ShortcutKeyChord.parse("Shift+F12")
        XCTAssertEqual(chord.displayString, "⇧F12")
    }

    func test_parses_glyph_form_with_letter_key() throws {
        let chord = try ShortcutKeyChord.parse("⌘+c")
        XCTAssertEqual(chord.displayString, "⌘C")
    }

    func test_parses_plain_letter_key() throws {
        let chord = try ShortcutKeyChord.parse("A")
        XCTAssertEqual(chord.displayString, "A")
    }

    func test_parses_special_keys() throws {
        XCTAssertEqual(try ShortcutKeyChord.parse("Command+Space").displayString, "⌘Space")
        XCTAssertEqual(try ShortcutKeyChord.parse("Command+Tab").displayString, "⌘⇥")
        XCTAssertEqual(try ShortcutKeyChord.parse("Command+Delete").displayString, "⌘⌫")
        XCTAssertEqual(try ShortcutKeyChord.parse("Command+ForwardDelete").displayString, "⌘⌦")
    }

    func test_rejects_modifiers_only() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("Command+Shift"))
    }

    func test_rejects_malformed_delimiters() {
        XCTAssertThrowsError(try ShortcutKeyChord.parse("+A"))
        XCTAssertThrowsError(try ShortcutKeyChord.parse("A++"))
        XCTAssertThrowsError(try ShortcutKeyChord.parse("++A"))
    }
}
