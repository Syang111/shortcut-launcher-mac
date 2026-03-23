import Foundation

struct AppSettingsStore {
    private let fileManager: FileManager
    private let bundleIdentifier: String

    init(
        fileManager: FileManager = .default,
        bundle: Bundle = .main,
        bundleIdentifier: String? = nil
    ) {
        self.fileManager = fileManager
        self.bundleIdentifier = bundleIdentifier
            ?? bundle.bundleIdentifier
            ?? "com.shiyang.shortcut-launcher"
    }

    func settingsURL() -> URL {
        Self.makeSettingsURL(fileManager: fileManager, bundleIdentifier: bundleIdentifier)
    }

    func load() throws -> AppSettings {
        let url = settingsURL()
        guard fileManager.fileExists(atPath: url.path) else {
            return .default
        }

        do {
            let data = try Data(contentsOf: url)
            let settings = try JSONDecoder().decode(AppSettings.self, from: data)
            _ = try settings.validatedToggleHotkey()
            return settings
        } catch {
            return .default
        }
    }

    func ensureSettingsFileExists() throws -> URL {
        let data = try JSONEncoder().encode(AppSettings.default)
        let url = settingsURL()
        try ensureFileExists(at: url, defaultContents: data)
        return url
    }

    func ensureFileExists(at url: URL, defaultContents: Data) throws {
        let directoryURL = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        guard !fileManager.fileExists(atPath: url.path) else {
            return
        }

        try defaultContents.write(to: url, options: .atomic)
    }

    private static func makeSettingsURL(fileManager: FileManager, bundleIdentifier: String) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)

        return baseURL
            .appendingPathComponent(bundleIdentifier, isDirectory: true)
            .appendingPathComponent("settings.json", isDirectory: false)
    }
}
