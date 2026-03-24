import Foundation
import XCTest
@testable import ShortcutLauncher

final class AppSettingsStoreTests: XCTestCase {
    private var rootURL: URL!
    private var fileManager: TestFileManager!
    private let bundleIdentifier = "com.shiyang.shortcut-launcher"

    override func setUpWithError() throws {
        try super.setUpWithError()
        rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        fileManager = TestFileManager(applicationSupportRoot: rootURL)
    }

    override func tearDownWithError() throws {
        if let rootURL {
            try? FileManager.default.removeItem(at: rootURL)
        }
        rootURL = nil
        fileManager = nil
        try super.tearDownWithError()
    }

    func test_canonical_settings_path_is_fixed() {
        let store = AppSettingsStore(bundleIdentifier: bundleIdentifier)

        XCTAssertEqual(
            store.settingsURL().path,
            NSString(string: "~/Library/Application Support/shortcut-launcher/settings.json").expandingTildeInPath
        )
    }

    func test_missing_settings_falls_back_to_option_space() throws {
        let store = makeStore()

        let settings = try store.load()

        XCTAssertEqual(settings.toggleHotkey, "Option+Space")
        XCTAssertEqual(settings.quickActionsHotkey, "Control+Option+Space")
    }

    func test_load_reads_existing_non_default_settings() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write(#"{"toggleHotkey":"Option+Escape","quickActionsHotkey":"Command+Shift+K"}"#, to: url)

        let settings = try store.load()

        XCTAssertEqual(
            settings,
            AppSettings(toggleHotkey: "Option+Escape", quickActionsHotkey: "Command+Shift+K")
        )
    }

    func test_load_migrates_legacy_settings_path_to_new_path() throws {
        let store = makeStore()
        let legacyURL = rootURL
            .appendingPathComponent(bundleIdentifier, isDirectory: true)
            .appendingPathComponent("settings.json", isDirectory: false)
        let expectedURL = store.settingsURL()
        try write(#"{"toggleHotkey":"Option+Escape","quickActionsHotkey":"Command+Shift+K"}"#, to: legacyURL)

        let settings = try store.load()

        XCTAssertEqual(
            settings,
            AppSettings(toggleHotkey: "Option+Escape", quickActionsHotkey: "Command+Shift+K")
        )
        XCTAssertTrue(fileManager.fileExists(atPath: expectedURL.path))
    }

    func test_invalid_json_throws_invalid_json_error() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write("not-json", to: url)

        XCTAssertThrowsError(try store.load()) { error in
            guard case .invalidJSON(let message) = error as? AppSettingsStoreError else {
                return XCTFail("unexpected error: \(error)")
            }

            XCTAssertTrue(message.contains(url.path))
            XCTAssertTrue(message.contains("invalid JSON"))
            XCTAssertNotEqual(message, url.path)
        }
    }

    func test_invalid_toggle_hotkey_throws_invalid_toggle_hotkey_error() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write(#"{"toggleHotkey":"Control++Space"}"#, to: url)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? AppSettingsStoreError,
                .invalidToggleHotkey("Control++Space")
            )
        }
    }

    func test_invalid_quick_actions_hotkey_throws_invalid_quick_actions_hotkey_error() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write(#"{"toggleHotkey":"Control+Space","quickActionsHotkey":"Control++Option+Space"}"#, to: url)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? AppSettingsStoreError,
                .invalidQuickActionsHotkey("Control++Option+Space")
            )
        }
    }

    func test_parser_supported_but_unregistrable_hotkey_is_rejected() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write(#"{"toggleHotkey":"F21"}"#, to: url)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? AppSettingsStoreError,
                .invalidToggleHotkey("F21")
            )
        }
    }

    func test_read_error_throws_read_failed_error() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)

        XCTAssertThrowsError(try store.load()) { error in
            guard case .readFailed(let message) = error as? AppSettingsStoreError else {
                return XCTFail("unexpected error: \(error)")
            }

            XCTAssertTrue(message.contains(url.path))
            XCTAssertTrue(message.contains("failed to read settings"))
            XCTAssertNotEqual(message, url.path)
        }
    }

    func test_toggle_hotkey_validation_accepts_option_space() throws {
        let settings = AppSettings.default

        XCTAssertEqual(try settings.validatedToggleHotkey().displayString, "⌥Space")
    }

    func test_toggle_hotkey_validation_rejects_malformed_value() {
        let settings = AppSettings(toggleHotkey: "Control++Space", quickActionsHotkey: "Control+Option+Space")

        XCTAssertThrowsError(try settings.validatedToggleHotkey())
    }

    func test_quick_actions_hotkey_validation_accepts_control_option_space() throws {
        let settings = AppSettings.default

        XCTAssertEqual(try settings.validatedQuickActionsHotkey().displayString, "⌃⌥Space")
    }

    func test_quick_actions_hotkey_validation_rejects_malformed_value() {
        let settings = AppSettings(toggleHotkey: "Control+Space", quickActionsHotkey: "Control++Option+Space")

        XCTAssertThrowsError(try settings.validatedQuickActionsHotkey())
    }

    func test_creating_settings_file_writes_exact_default_json() throws {
        let store = makeStore()

        let url = try store.ensureSettingsFileExists()
        let data = try Data(contentsOf: url)
        let settings = try JSONDecoder().decode(AppSettings.self, from: data)

        XCTAssertEqual(settings, .default)
    }

    func test_ensure_settings_file_exists_does_not_overwrite_existing_settings() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write(#"{"toggleHotkey":"Option+Escape","quickActionsHotkey":"Command+Shift+K"}"#, to: url)

        let ensuredURL = try store.ensureSettingsFileExists()
        let settings = try store.load()

        XCTAssertEqual(ensuredURL, url)
        XCTAssertEqual(
            settings,
            AppSettings(toggleHotkey: "Option+Escape", quickActionsHotkey: "Command+Shift+K")
        )
    }

    func test_ensure_settings_file_exists_backfills_missing_quick_actions_hotkey() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write(#"{"toggleHotkey":"Option+Escape"}"#, to: url)

        let ensuredURL = try store.ensureSettingsFileExists()
        let settings = try store.load()

        XCTAssertEqual(ensuredURL, url)
        XCTAssertEqual(settings.toggleHotkey, "Option+Escape")
        XCTAssertEqual(settings.quickActionsHotkey, "Control+Option+Space")
    }

    @MainActor
    func test_existing_canonical_user_shortcuts_path_default_file_content_remains_empty_array() async throws {
        let repository = ShortcutRepository(
            resourceLoader: InMemoryShortcutResourceLoader(builtin: "[]", user: nil),
            diagnosticsStore: DiagnosticsStore(),
            fileManager: fileManager,
            bundleIdentifier: bundleIdentifier
        )

        let url = try await repository.ensureUserOverrideFileExists()
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [Any]

        XCTAssertEqual(
            url.path,
            rootURL
                .appendingPathComponent("shortcut-launcher", isDirectory: true)
                .appendingPathComponent("shortcuts.user.json", isDirectory: false)
                .path
        )
        XCTAssertEqual(json?.count, 0)
    }

    @MainActor
    func test_ensure_user_override_file_seeds_from_builtin_records_for_first_open() async throws {
        let repository = ShortcutRepository(
            resourceLoader: InMemoryShortcutResourceLoader(
                builtin: #"[{"id":"finder.copy","app":"Finder","action":"Copy","shortcut":"Command+C","tokens":["copy item"]}]"#,
                user: nil
            ),
            diagnosticsStore: DiagnosticsStore(),
            fileManager: fileManager,
            bundleIdentifier: bundleIdentifier
        )

        let url = try await repository.ensureUserOverrideFileExists()
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        let first = try XCTUnwrap(json?.first)

        XCTAssertEqual(first["app"] as? String, "Finder")
        XCTAssertEqual(first["action"] as? String, "Copy")
        XCTAssertEqual(first["shortcut"] as? String, "Command+C")
        XCTAssertEqual(first["hints"] as? [String], ["copy item"])
        XCTAssertNil(first["id"])
    }

    @MainActor
    func test_ensure_user_override_file_migrates_legacy_path_to_new_path() async throws {
        let legacyURL = rootURL
            .appendingPathComponent(bundleIdentifier, isDirectory: true)
            .appendingPathComponent("shortcuts.user.json", isDirectory: false)
        let legacyRaw = #"[{"app":"Safari","action":"Close Tab","shortcut":"Command+W"}]"#
        try write(legacyRaw, to: legacyURL)

        let repository = ShortcutRepository(
            resourceLoader: InMemoryShortcutResourceLoader(builtin: "[]", user: nil),
            diagnosticsStore: DiagnosticsStore(),
            fileManager: fileManager,
            bundleIdentifier: bundleIdentifier
        )

        let url = try await repository.ensureUserOverrideFileExists()
        let data = try Data(contentsOf: url)

        XCTAssertEqual(
            url.path,
            rootURL
                .appendingPathComponent("shortcut-launcher", isDirectory: true)
                .appendingPathComponent("shortcuts.user.json", isDirectory: false)
                .path
        )
        XCTAssertEqual(String(decoding: data, as: UTF8.self), legacyRaw)
    }

    private func makeStore() -> AppSettingsStore {
        AppSettingsStore(
            fileManager: fileManager,
            bundleIdentifier: bundleIdentifier
        )
    }

    private func write(_ raw: String, to url: URL) throws {
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(raw.utf8).write(to: url)
    }
}

private final class TestFileManager: FileManager {
    private let applicationSupportRoot: URL

    init(applicationSupportRoot: URL) {
        self.applicationSupportRoot = applicationSupportRoot
        super.init()
    }

    override func urls(for directory: SearchPathDirectory, in domainMask: SearchPathDomainMask) -> [URL] {
        if directory == .applicationSupportDirectory, domainMask == .userDomainMask {
            return [applicationSupportRoot]
        }

        return super.urls(for: directory, in: domainMask)
    }
}

private final class InMemoryShortcutResourceLoader: ShortcutResourceLoading {
    private let builtinPayload: Data
    private let userPayload: Data?

    init(builtin: String, user: String?) {
        self.builtinPayload = Data(builtin.utf8)
        self.userPayload = user.map { Data($0.utf8) }
    }

    func builtinData() throws -> Data {
        builtinPayload
    }

    func userOverrideData() throws -> Data? {
        userPayload
    }
}
