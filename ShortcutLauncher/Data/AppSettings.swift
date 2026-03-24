import Foundation

enum AppSettingsValidationError: Error, Equatable {
    case invalidToggleHotkey(String)
    case invalidQuickActionsHotkey(String)
}

struct AppSettings: Codable, Equatable {
    static let fallbackToggleHotkey = "Option+Space"
    static let fallbackQuickActionsHotkey = "Control+Option+Space"
    static let `default` = AppSettings(
        toggleHotkey: fallbackToggleHotkey,
        quickActionsHotkey: fallbackQuickActionsHotkey
    )

    var toggleHotkey: String
    var quickActionsHotkey: String

    private enum CodingKeys: String, CodingKey {
        case toggleHotkey
        case quickActionsHotkey
    }

    init(
        toggleHotkey: String,
        quickActionsHotkey: String = fallbackQuickActionsHotkey
    ) {
        self.toggleHotkey = toggleHotkey
        self.quickActionsHotkey = quickActionsHotkey
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        toggleHotkey = try container.decode(String.self, forKey: .toggleHotkey)
        quickActionsHotkey = try container.decodeIfPresent(String.self, forKey: .quickActionsHotkey)
            ?? Self.fallbackQuickActionsHotkey
    }

    func validatedToggleHotkey() throws -> ShortcutKeyChord {
        do {
            let chord = try ShortcutKeyChord.parse(toggleHotkey)
            guard makeGlobalHotkeyDescriptor(for: chord) != nil else {
                throw AppSettingsValidationError.invalidToggleHotkey(toggleHotkey)
            }
            return chord
        } catch {
            throw AppSettingsValidationError.invalidToggleHotkey(toggleHotkey)
        }
    }

    func validatedQuickActionsHotkey() throws -> ShortcutKeyChord {
        do {
            let chord = try ShortcutKeyChord.parse(quickActionsHotkey)
            guard makeGlobalHotkeyDescriptor(for: chord) != nil else {
                throw AppSettingsValidationError.invalidQuickActionsHotkey(quickActionsHotkey)
            }
            return chord
        } catch {
            throw AppSettingsValidationError.invalidQuickActionsHotkey(quickActionsHotkey)
        }
    }
}
