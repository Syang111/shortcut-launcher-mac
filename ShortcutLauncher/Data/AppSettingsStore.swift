import Foundation

protocol AppSettingsProviding {
    func settingsURL() -> URL
    func load() throws -> AppSettings
    func loadUnvalidated() throws -> AppSettings
}

enum AppSettingsStoreError: Error, Equatable, LocalizedError {
    case invalidJSON(String)
    case invalidToggleHotkey(String)
    case invalidQuickActionsHotkey(String)
    case readFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidJSON(let message),
             .invalidToggleHotkey(let message),
             .invalidQuickActionsHotkey(let message),
             .readFailed(let message):
            return message
        }
    }
}

struct AppSettingsStore: AppSettingsProviding {
    private static let appSupportFolderName = "shortcut-launcher"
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
        let settings = try loadUnvalidated()

        do {
            _ = try settings.validatedToggleHotkey()
            _ = try settings.validatedQuickActionsHotkey()
        } catch let error as AppSettingsValidationError {
            switch error {
            case .invalidToggleHotkey(let value):
                throw AppSettingsStoreError.invalidToggleHotkey(value)
            case .invalidQuickActionsHotkey(let value):
                throw AppSettingsStoreError.invalidQuickActionsHotkey(value)
            }
        }

        return settings
    }

    func loadUnvalidated() throws -> AppSettings {
        let url = settingsURL()
        try migrateLegacySettingsFileIfNeeded(to: url)
        guard fileManager.fileExists(atPath: url.path) else {
            return .default
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw AppSettingsStoreError.readFailed(
                "failed to read settings at \(url.path): \(error.localizedDescription)"
            )
        }

        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            throw AppSettingsStoreError.invalidJSON(
                "invalid JSON in \(url.path): \(error.localizedDescription)"
            )
        }
    }

    func ensureSettingsFileExists() throws -> URL {
        let url = settingsURL()
        try migrateLegacySettingsFileIfNeeded(to: url)
        let directoryURL = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        if fileManager.fileExists(atPath: url.path) {
            let canonicalData = try JSONEncoder().encode(try loadUnvalidated())
            let existingData = try Data(contentsOf: url)

            if existingData != canonicalData {
                try canonicalData.write(to: url, options: .atomic)
            }
        } else {
            let data = try JSONEncoder().encode(AppSettings.default)
            try data.write(to: url, options: .atomic)
        }

        return url
    }

    private static func makeSettingsURL(fileManager: FileManager, bundleIdentifier: String) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)
        let folderName = bundleIdentifier == "com.shiyang.shortcut-launcher"
            ? appSupportFolderName
            : bundleIdentifier

        return baseURL
            .appendingPathComponent(folderName, isDirectory: true)
            .appendingPathComponent("settings.json", isDirectory: false)
    }

    private static func makeLegacySettingsURL(fileManager: FileManager, bundleIdentifier: String) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)

        return baseURL
            .appendingPathComponent(bundleIdentifier, isDirectory: true)
            .appendingPathComponent("settings.json", isDirectory: false)
    }

    private func migrateLegacySettingsFileIfNeeded(to url: URL) throws {
        guard !fileManager.fileExists(atPath: url.path) else {
            return
        }

        let legacyURL = Self.makeLegacySettingsURL(fileManager: fileManager, bundleIdentifier: bundleIdentifier)
        guard fileManager.fileExists(atPath: legacyURL.path) else {
            return
        }

        let directoryURL = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        do {
            try fileManager.moveItem(at: legacyURL, to: url)
        } catch {
            let data = try Data(contentsOf: legacyURL)
            try data.write(to: url, options: .atomic)
        }
    }
}
