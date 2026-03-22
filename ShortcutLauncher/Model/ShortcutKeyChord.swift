import Foundation

enum Modifier: CaseIterable {
    case control
    case option
    case shift
    case command

    var glyph: String {
        switch self {
        case .control:
            return "⌃"
        case .option:
            return "⌥"
        case .shift:
            return "⇧"
        case .command:
            return "⌘"
        }
    }
}

struct ShortcutKeyChord: Equatable {
    let modifiers: [Modifier]
    let key: String

    var displayString: String {
        modifiers.map(\.glyph).joined() + keyGlyph
    }

    private var keyGlyph: String {
        key
    }

    static func parse(_ raw: String) throws -> ShortcutKeyChord {
        let parts = raw.split(separator: "+", omittingEmptySubsequences: false)
        if parts.isEmpty {
            throw ParseError.invalidFormat
        }

        var modifiers = Set<Modifier>()
        var terminalKey: String?

        for part in parts {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                throw ParseError.invalidFormat
            }

            let normalized = trimmed.lowercased()
            if let modifier = modifierSynonyms[normalized] {
                modifiers.insert(modifier)
                continue
            }

            if terminalKey != nil {
                throw ParseError.multipleTerminalKeys
            }

            guard let keyGlyph = terminalKeyGlyph(from: trimmed) else {
                throw ParseError.unknownKey
            }
            terminalKey = keyGlyph
        }

        guard let key = terminalKey else {
            throw ParseError.missingTerminalKey
        }

        let orderedModifiers = Modifier.allCases.filter { modifiers.contains($0) }
        return ShortcutKeyChord(modifiers: orderedModifiers, key: key)
    }
}

private enum ParseError: Error {
    case invalidFormat
    case missingTerminalKey
    case multipleTerminalKeys
    case unknownKey
}

private let modifierSynonyms: [String: Modifier] = [
    "control": .control,
    "ctrl": .control,
    "ctl": .control,
    "⌃": .control,
    "option": .option,
    "opt": .option,
    "alt": .option,
    "⌥": .option,
    "shift": .shift,
    "⇧": .shift,
    "command": .command,
    "cmd": .command,
    "⌘": .command
]

private let terminalSynonyms: [String: String] = [
    "esc": "Escape",
    "enter": "Return",
    "del": "Delete"
]

private let punctuationKeyNames: [String: String] = [
    "comma": ",",
    "period": ".",
    "slash": "/",
    "backslash": "\\",
    "semicolon": ";",
    "quote": "'",
    "backtick": "`",
    "minus": "-",
    "equal": "=",
    "leftbracket": "[",
    "rightbracket": "]"
]

private let arrowKeyNames: [String: String] = [
    "left": "←",
    "arrowleft": "←",
    "right": "→",
    "arrowright": "→",
    "up": "↑",
    "arrowup": "↑",
    "down": "↓",
    "arrowdown": "↓"
]

private func terminalKeyGlyph(from raw: String) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
        return nil
    }

    let normalized = trimmed.lowercased()

    if let synonym = terminalSynonyms[normalized] {
        return namedKeyGlyph(for: synonym.lowercased())
    }

    if let glyph = punctuationKeyNames[normalized] {
        return glyph
    }

    if let glyph = arrowKeyNames[normalized] {
        return glyph
    }

    if let glyph = namedKeyGlyph(for: normalized) {
        return glyph
    }

    if trimmed.count == 1,
       trimmed.unicodeScalars.count == 1,
       let scalar = trimmed.unicodeScalars.first {
        if CharacterSet.letters.contains(scalar) {
            guard scalar.isASCII else {
                return nil
            }
            let uppercased = trimmed.uppercased()
            guard uppercased.count == 1 else {
                return nil
            }
            return uppercased
        }
        if CharacterSet.decimalDigits.contains(scalar) {
            return trimmed
        }
        if let glyph = punctuationGlyph(for: trimmed) {
            return glyph
        }
    }

    if let functionKey = functionKeyGlyph(for: normalized) {
        return functionKey
    }

    return nil
}

private func namedKeyGlyph(for normalized: String) -> String? {
    switch normalized {
    case "escape", "⎋":
        return "⎋"
    case "return", "↩":
        return "↩"
    case "space":
        return "Space"
    case "tab", "⇥":
        return "⇥"
    case "delete", "⌫":
        return "⌫"
    case "forwarddelete", "⌦":
        return "⌦"
    default:
        return nil
    }
}

private func functionKeyGlyph(for normalized: String) -> String? {
    guard normalized.hasPrefix("f") else {
        return nil
    }
    let numberPart = normalized.dropFirst()
    guard let number = Int(numberPart), number > 0 else {
        return nil
    }
    return "F\(number)"
}

private func punctuationGlyph(for raw: String) -> String? {
    let glyphs: Set<String> = [",", ".", "/", "\\", ";", "'", "`", "-", "=", "[", "]"]
    return glyphs.contains(raw) ? raw : nil
}
