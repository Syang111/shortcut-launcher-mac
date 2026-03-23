import Foundation

struct AppSettings: Codable, Equatable {
    static let fallbackToggleHotkey = "Control+Space"
    static let `default` = AppSettings(toggleHotkey: fallbackToggleHotkey)

    var toggleHotkey: String

    func validatedToggleHotkey() throws -> ShortcutKeyChord {
        do {
            return try ShortcutKeyChord.parse(toggleHotkey)
        } catch {
            throw RepositoryError.invalidRecord("field 'toggleHotkey' must be a valid key chord")
        }
    }
}
