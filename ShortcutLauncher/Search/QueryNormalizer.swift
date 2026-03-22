import Foundation

enum QueryNormalizer {
    static func normalize(_ raw: String) -> String {
        let compatibilityMapped = raw.precomposedStringWithCompatibilityMapping.lowercased()

        var normalized = ""
        normalized.reserveCapacity(compatibilityMapped.count)
        var needsSeparator = false

        for scalar in compatibilityMapped.unicodeScalars {
            let scalarString = String(scalar)

            if let replacement = glyphWordReplacements[scalarString] {
                appendToken(replacement, to: &normalized)
                needsSeparator = true
                continue
            }

            if CharacterSet.whitespacesAndNewlines.contains(scalar) || isSeparator(scalar) {
                if !normalized.isEmpty {
                    needsSeparator = true
                }
                continue
            }

            if isSearchable(scalar) {
                if needsSeparator, !normalized.isEmpty {
                    normalized.append(" ")
                }
                normalized.unicodeScalars.append(scalar)
                needsSeparator = false
                continue
            }

            if !normalized.isEmpty {
                needsSeparator = true
            }
        }

        return normalized.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func tokenize(_ raw: String) -> [String] {
        normalize(raw)
            .split(separator: " ")
            .map(String.init)
    }

    private static func appendToken(_ token: String, to normalized: inout String) {
        guard !token.isEmpty else {
            return
        }

        if !normalized.isEmpty {
            normalized.append(" ")
        }
        normalized.append(token)
    }

    private static func isSearchable(_ scalar: UnicodeScalar) -> Bool {
        CharacterSet.alphanumerics.contains(scalar)
    }

    private static func isSeparator(_ scalar: UnicodeScalar) -> Bool {
        CharacterSet.punctuationCharacters.contains(scalar)
            || CharacterSet.symbols.contains(scalar)
    }
}

private let glyphWordReplacements: [String: String] = [
    "⌘": "command",
    "⌥": "option",
    "⇧": "shift",
    "⌃": "control",
    "⎋": "escape",
    "↩": "return",
    "⇥": "tab",
    "⌫": "delete",
    "⌦": "forward delete",
    "←": "left",
    "→": "right",
    "↑": "up",
    "↓": "down"
]
