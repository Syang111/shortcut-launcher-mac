import Foundation

enum AppSettingsValidationError: Error, Equatable {
    case invalidToggleHotkey(String)
}

struct AppSettings: Codable, Equatable {
    static let fallbackToggleHotkey = "Control+Space"
    static let `default` = AppSettings(toggleHotkey: fallbackToggleHotkey)

    var toggleHotkey: String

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
}
