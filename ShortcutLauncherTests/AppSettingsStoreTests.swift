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
            NSString(string: "~/Library/Application Support/com.shiyang.shortcut-launcher/settings.json").expandingTildeInPath
        )
    }

    func test_missing_settings_falls_back_to_control_space() throws {
        let store = makeStore()

        let settings = try store.load()

        XCTAssertEqual(settings.toggleHotkey, "Control+Space")
    }

    func test_invalid_json_throws_invalid_json_error() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try write("not-json", to: url)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? AppSettingsStoreError,
                .invalidJSON(url.path)
            )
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

    func test_read_error_throws_read_failed_error() throws {
        let store = makeStore()
        let url = store.settingsURL()
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)

        XCTAssertThrowsError(try store.load()) { error in
            XCTAssertEqual(
                error as? AppSettingsStoreError,
                .readFailed(url.path)
            )
        }
    }

    func test_toggle_hotkey_validation_accepts_control_space() throws {
        let settings = AppSettings(toggleHotkey: "Control+Space")

        XCTAssertEqual(try settings.validatedToggleHotkey().displayString, "⌃Space")
    }

    func test_toggle_hotkey_validation_rejects_malformed_value() {
        let settings = AppSettings(toggleHotkey: "Control++Space")

        XCTAssertThrowsError(try settings.validatedToggleHotkey())
    }

    func test_creating_settings_file_writes_exact_default_json() throws {
        let store = makeStore()

        let url = try store.ensureSettingsFileExists()
        let data = try Data(contentsOf: url)
        let rawJSON = String(decoding: data, as: UTF8.self)

        XCTAssertEqual(rawJSON, #"{"toggleHotkey":"Control+Space"}"#)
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
                .appendingPathComponent(bundleIdentifier, isDirectory: true)
                .appendingPathComponent("shortcuts.user.json", isDirectory: false)
                .path
        )
        XCTAssertEqual(json?.count, 0)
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
