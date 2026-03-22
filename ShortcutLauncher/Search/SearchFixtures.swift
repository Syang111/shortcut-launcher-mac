enum SearchFixtures {
    static func records() -> [ShortcutRecord] {
        [
            ShortcutRecord(
                id: "finder.copy",
                app: "Finder",
                bundleID: "com.apple.finder",
                action: "Copy",
                shortcut: "Command+C",
                tokens: ["duplicate selection", "copy item"],
                category: nil,
                source: .builtin
            ),
            ShortcutRecord(
                id: "notes.copy.link",
                app: "Notes",
                bundleID: "com.apple.notes",
                action: "Copy Link",
                shortcut: "Shift+Command+L",
                tokens: ["copy", "share link"],
                category: nil,
                source: .builtin
            ),
            ShortcutRecord(
                id: "safari.close.tab",
                app: "Safari",
                bundleID: "com.apple.safari",
                action: "Close Tab",
                shortcut: "Command+W",
                tokens: ["close current tab"],
                category: nil,
                source: .builtin
            ),
            ShortcutRecord(
                id: "chrome.close.tab",
                app: "Google Chrome",
                bundleID: "com.google.chrome",
                action: "Close Tab",
                shortcut: "Command+W",
                tokens: ["close current tab"],
                category: nil,
                source: .builtin
            ),
            ShortcutRecord(
                id: "macos.screenshot.area",
                app: "macOS",
                bundleID: nil,
                action: "Capture Selected Area",
                shortcut: "Shift+Command+4",
                tokens: ["screenshot", "screen capture", "jie tu", "截图", "区域截图"],
                category: nil,
                source: .builtin
            ),
            ShortcutRecord(
                id: "screen.studio.start.recording",
                app: "Screen Studio",
                bundleID: "com.screenstudio.app",
                action: "Start Recording",
                shortcut: "Control+Option+R",
                tokens: ["screen recorder", "record"],
                category: nil,
                source: .builtin
            )
        ]
    }

    static func makeIndex() -> SearchIndex {
        try! SearchIndex(records: records())
    }

    static func makeLargeIndex() -> SearchIndex {
        let extraRecords = (0..<30).map { index in
            ShortcutRecord(
                id: "bulk.copy.\(index)",
                app: "Bulk App \(index)",
                bundleID: nil,
                action: "Duplicate Item \(index)",
                shortcut: "Command+\(index % 10)",
                tokens: ["copy helper", "copy"],
                category: nil,
                source: .builtin
            )
        }

        return try! SearchIndex(records: records() + extraRecords)
    }
}
