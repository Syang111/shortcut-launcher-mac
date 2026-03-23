struct ShortcutRecordDTO: Codable {
    let id: String?
    let app: String
    let bundleID: String?
    let action: String
    let shortcut: String
    let hints: [String]?
    // Legacy compatibility for existing user files.
    let tokens: [String]?
    let category: String?
}

struct ShortcutRecord: Equatable, Identifiable {
    let id: String
    let app: String
    let bundleID: String?
    let action: String
    let shortcut: String
    let tokens: [String]?
    let category: String?
    var source: ShortcutSource
}
