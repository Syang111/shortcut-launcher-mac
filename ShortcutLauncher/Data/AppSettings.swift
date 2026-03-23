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
            return try ShortcutKeyChord.parse(toggleHotkey)
        } catch {
            throw AppSettingsValidationError.invalidToggleHotkey(toggleHotkey)
        }
    }
}
