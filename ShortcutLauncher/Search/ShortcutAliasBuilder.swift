import Foundation

enum ShortcutAliasBuilder {
    static func aliases(for record: ShortcutRecord) throws -> [String] {
        let chord = try ShortcutKeyChord.parse(record.shortcut)

        var orderedAliases: [String] = []
        var seen = Set<String>()

        func insert(_ alias: String) {
            guard !alias.isEmpty else {
                return
            }

            if seen.insert(alias).inserted {
                orderedAliases.append(alias)
            }
        }

        func insertPhraseAliases(from raw: String) {
            let normalized = QueryNormalizer.normalize(raw)
            guard !normalized.isEmpty else {
                return
            }

            insert(normalized)
            for token in normalized.split(separator: " ") {
                insert(String(token))
            }
        }

        insertPhraseAliases(from: record.app)
        insertPhraseAliases(from: record.action)
        for token in record.tokens ?? [] {
            insertPhraseAliases(from: token)
        }

        for alias in shortcutAliases(for: chord) {
            insert(alias)
            insert(QueryNormalizer.normalize(alias))
        }

        return orderedAliases
    }

    private static func shortcutAliases(for chord: ShortcutKeyChord) -> [String] {
        let canonicalModifiers = chord.modifiers.map(\.canonicalSearchName)
        let abbreviatedModifiers = chord.modifiers.map(\.abbreviatedSearchName)
        let keyToken = searchableKeyToken(for: chord.key)
        let glyphAlias = chord.displayString.lowercased()

        var aliases: [String] = [glyphAlias]

        if canonicalModifiers.isEmpty {
            aliases.append(keyToken)
            return aliases
        }

        aliases.append(canonicalModifiers.joined(separator: " ") + " " + keyToken)
        aliases.append(canonicalModifiers.joined(separator: "+") + "+" + keyToken)

        if abbreviatedModifiers != canonicalModifiers {
            aliases.append(abbreviatedModifiers.joined(separator: " ") + " " + keyToken)
        }

        return aliases
    }

    private static func searchableKeyToken(for key: String) -> String {
        switch key {
        case ",":
            return "comma"
        case ".":
            return "period"
        case "/":
            return "slash"
        case "\\":
            return "backslash"
        case ";":
            return "semicolon"
        case "'":
            return "quote"
        case "`":
            return "backtick"
        case "-":
            return "minus"
        case "=":
            return "equal"
        case "[":
            return "left bracket"
        case "]":
            return "right bracket"
        case "⎋":
            return "escape"
        case "↩":
            return "return"
        case "Space":
            return "space"
        case "⇥":
            return "tab"
        case "⌫":
            return "delete"
        case "⌦":
            return "forward delete"
        case "←":
            return "left"
        case "→":
            return "right"
        case "↑":
            return "up"
        case "↓":
            return "down"
        default:
            return key.lowercased()
        }
    }
}

private extension Modifier {
    var canonicalSearchName: String {
        switch self {
        case .control:
            return "control"
        case .option:
            return "option"
        case .shift:
            return "shift"
        case .command:
            return "command"
        }
    }

    var abbreviatedSearchName: String {
        switch self {
        case .control:
            return "ctrl"
        case .option:
            return "opt"
        case .shift:
            return "shift"
        case .command:
            return "cmd"
        }
    }
}
