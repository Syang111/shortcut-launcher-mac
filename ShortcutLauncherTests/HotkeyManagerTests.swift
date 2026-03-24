import Carbon
import Foundation
import XCTest
@testable import ShortcutLauncher

@MainActor
final class HotkeyManagerTests: XCTestCase {
    func test_startup_default_attempts_option_space_not_control_space() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let quickActionsRegistrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let quickActionsManager = HotkeyManager(
            diagnosticsStore: diagnosticsStore,
            registrar: quickActionsRegistrar
        )
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(results: [.success(.default)]),
            hotkeyManager: manager,
            quickActionsHotkeyManager: quickActionsManager
        )

        try environment.configureInitialHotkeyForTesting()

        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Space)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(optionKey)])
        XCTAssertEqual(quickActionsRegistrar.attempts.map(\.keyCode), [UInt32(kVK_Space)])
        XCTAssertEqual(
            quickActionsRegistrar.attempts.map(\.modifiers),
            [UInt32(controlKey | optionKey)]
        )
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Space")
        XCTAssertEqual(quickActionsManager.activeHotkeyStringForTesting, "Control+Option+Space")
    }

    func test_invalid_settings_preserve_previously_working_hotkey() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let quickActionsRegistrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let quickActionsManager = HotkeyManager(
            diagnosticsStore: diagnosticsStore,
            registrar: quickActionsRegistrar
        )
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [
                    .success(AppSettings(toggleHotkey: "Option+Escape", quickActionsHotkey: "Control+Option+K")),
                    .failure(AppSettingsStoreError.invalidJSON("invalid JSON in settings.json"))
                ]
            ),
            hotkeyManager: manager,
            quickActionsHotkeyManager: quickActionsManager
        )

        try environment.configureInitialHotkeyForTesting()
        try environment.reloadHotkeyFromSettingsForTesting()

        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Escape)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(optionKey)])
        XCTAssertEqual(quickActionsRegistrar.attempts.map(\.keyCode), [UInt32(kVK_ANSI_K)])
        XCTAssertEqual(
            quickActionsRegistrar.attempts.map(\.modifiers),
            [UInt32(controlKey | optionKey)]
        )
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Escape")
        XCTAssertEqual(quickActionsManager.activeHotkeyStringForTesting, "Control+Option+K")
        XCTAssertTrue(diagnosticsStore.contains("failed to reload settings"))
    }

    func test_invalid_settings_records_diagnostics_before_startup_fallback() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let quickActionsRegistrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let quickActionsManager = HotkeyManager(
            diagnosticsStore: diagnosticsStore,
            registrar: quickActionsRegistrar
        )
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [.failure(AppSettingsStoreError.invalidJSON("invalid JSON in settings.json"))]
            ),
            hotkeyManager: manager,
            quickActionsHotkeyManager: quickActionsManager
        )

        try environment.configureInitialHotkeyForTesting()

        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Space)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(optionKey)])
        XCTAssertEqual(quickActionsRegistrar.attempts.map(\.keyCode), [UInt32(kVK_Space)])
        XCTAssertEqual(
            quickActionsRegistrar.attempts.map(\.modifiers),
            [UInt32(controlKey | optionKey)]
        )
        XCTAssertTrue(diagnosticsStore.contains("failed to load settings"))
        XCTAssertEqual(diagnosticsStore.entries.first?.level, .error)
    }

    func test_invalid_quick_actions_hotkey_does_not_block_main_search_hotkey() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let quickActionsRegistrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let quickActionsManager = HotkeyManager(
            diagnosticsStore: diagnosticsStore,
            registrar: quickActionsRegistrar
        )
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [
                    .success(AppSettings(toggleHotkey: "Option+Escape", quickActionsHotkey: "Control+Ghost"))
                ]
            ),
            hotkeyManager: manager,
            quickActionsHotkeyManager: quickActionsManager
        )

        try environment.configureInitialHotkeyForTesting()

        XCTAssertEqual(registrar.attempts, [
            TestGlobalHotkeyRegistrar.Attempt(
                keyCode: UInt32(kVK_Escape),
                modifiers: UInt32(optionKey)
            )
        ])
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Escape")
        XCTAssertEqual(quickActionsRegistrar.attempts, [
            TestGlobalHotkeyRegistrar.Attempt(
                keyCode: UInt32(kVK_Space),
                modifiers: UInt32(controlKey | optionKey)
            )
        ])
        XCTAssertEqual(quickActionsManager.activeHotkeyStringForTesting, "Control+Option+Space")
        XCTAssertTrue(diagnosticsStore.contains("failed to validate hotkey 'Control+Ghost'"))
    }

    func test_when_configured_and_fallback_registration_fail_no_hotkey_remains_active() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar(
            failuresByHotkey: [
                "Option+Escape": TestGlobalHotkeyRegistrar.RegistrarFailure(status: -987),
                "Option+Space": TestGlobalHotkeyRegistrar.RegistrarFailure(status: -988)
            ]
        )
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)

        let outcome = try manager.registerToggle(
            preferredHotkey: "Option+Escape",
            fallbackHotkey: AppSettings.fallbackToggleHotkey,
            handler: { true }
        )

        XCTAssertNil(outcome.activeHotkey)
        XCTAssertEqual(outcome.attemptedHotkeys, ["Option+Escape", "Option+Space"])
        XCTAssertNil(manager.activeHotkeyStringForTesting)
        XCTAssertTrue(diagnosticsStore.contains("Option+Escape"))
        XCTAssertTrue(diagnosticsStore.contains("Option+Space"))
    }

    func test_settings_and_shortcut_reload_fail_independently_without_blocking_each_other() async throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let quickActionsRegistrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let quickActionsManager = HotkeyManager(
            diagnosticsStore: diagnosticsStore,
            registrar: quickActionsRegistrar
        )
        let reloadCoordinator = TestReloadCoordinator()
        reloadCoordinator.reloadError = TestFailure(message: "shortcut reload failed")

        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [
                    .success(.default),
                    .failure(AppSettingsStoreError.invalidJSON("invalid JSON in settings.json")),
                    .success(AppSettings(toggleHotkey: "Option+Escape", quickActionsHotkey: "Control+Option+K"))
                ]
            ),
            hotkeyManager: manager,
            quickActionsHotkeyManager: quickActionsManager,
            reloadCoordinator: reloadCoordinator
        )

        try environment.configureInitialHotkeyForTesting()
        try environment.reloadHotkeyFromSettingsForTesting()
        await environment.reloadUserOverridesForTesting()
        try environment.reloadHotkeyFromSettingsForTesting()

        XCTAssertTrue(diagnosticsStore.contains("failed to reload settings"))
        XCTAssertTrue(diagnosticsStore.contains("failed to reload user overrides"))
        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Space), UInt32(kVK_Escape)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(optionKey), UInt32(optionKey)])
        XCTAssertEqual(quickActionsRegistrar.attempts.map(\.keyCode), [UInt32(kVK_Space), UInt32(kVK_ANSI_K)])
        XCTAssertEqual(
            quickActionsRegistrar.attempts.map(\.modifiers),
            [UInt32(controlKey | optionKey), UInt32(controlKey | optionKey)]
        )
        XCTAssertEqual(reloadCoordinator.reloadCallCount, 1)
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Escape")
        XCTAssertEqual(quickActionsManager.activeHotkeyStringForTesting, "Control+Option+K")
    }

    func test_real_watcher_callbacks_keep_settings_and_shortcut_reload_failures_independent() async throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let settingsURL = rootURL.appendingPathComponent("settings.json")
        let userShortcutsURL = rootURL.appendingPathComponent("shortcuts.user.json")
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(#"{"toggleHotkey":"Option+Space"}"#.utf8).write(to: settingsURL)
        try Data("[]".utf8).write(to: userShortcutsURL)

        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let reloadCoordinator = TestReloadCoordinator(userURL: userShortcutsURL)
        reloadCoordinator.reloadError = TestFailure(message: "shortcut reload failed")
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: FileBackedAppSettingsProvider(url: settingsURL),
            hotkeyManager: manager,
            reloadCoordinator: reloadCoordinator
        )

        try environment.configureInitialHotkeyForTesting()

        let settingsWatcher = UserOverrideWatcher()
        let shortcutsWatcher = UserOverrideWatcher()
        defer {
            settingsWatcher.stop()
            shortcutsWatcher.stop()
            try? FileManager.default.removeItem(at: rootURL)
        }

        let invalidSettingsReloaded = expectation(description: "invalid settings reload")
        let shortcutReloaded = expectation(description: "shortcut reload")
        let validSettingsReloaded = expectation(description: "valid settings reload")
        let settingsShouldStayQuietForShortcutWrite = expectation(
            description: "settings watcher stays quiet for shortcut write"
        )
        settingsShouldStayQuietForShortcutWrite.isInverted = true
        var settingsReloadCount = 0
        var allowSecondSettingsReload = false

        settingsWatcher.start(url: settingsURL) {
            Task { @MainActor in
                settingsReloadCount += 1
                try? environment.reloadHotkeyFromSettingsForTesting()

                if settingsReloadCount == 1 {
                    invalidSettingsReloaded.fulfill()
                } else if settingsReloadCount == 2, allowSecondSettingsReload {
                    validSettingsReloaded.fulfill()
                } else {
                    settingsShouldStayQuietForShortcutWrite.fulfill()
                }
            }
        }

        shortcutsWatcher.start(url: userShortcutsURL) {
            Task { @MainActor in
                await environment.reloadUserOverridesForTesting()
                shortcutReloaded.fulfill()
            }
        }

        try Data("{".utf8).write(to: settingsURL, options: .atomic)
        await fulfillment(of: [invalidSettingsReloaded], timeout: 2.0)

        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Space")
        XCTAssertTrue(diagnosticsStore.contains("failed to reload settings"))
        XCTAssertEqual(reloadCoordinator.reloadCallCount, 0)

        try Data(#"[{"id":"changed"}]"#.utf8).write(to: userShortcutsURL, options: .atomic)
        await fulfillment(
            of: [shortcutReloaded, settingsShouldStayQuietForShortcutWrite],
            timeout: 1.0
        )

        XCTAssertTrue(diagnosticsStore.contains("failed to reload user overrides"))
        XCTAssertEqual(reloadCoordinator.reloadCallCount, 1)
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Space")
        XCTAssertEqual(settingsReloadCount, 1)

        allowSecondSettingsReload = true
        try Data(#"{"toggleHotkey":"Option+Escape"}"#.utf8).write(to: settingsURL, options: .atomic)
        await fulfillment(of: [validSettingsReloaded], timeout: 2.0)

        XCTAssertEqual(
            registrar.attempts,
            [
                TestGlobalHotkeyRegistrar.Attempt(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey)),
                TestGlobalHotkeyRegistrar.Attempt(keyCode: UInt32(kVK_Escape), modifiers: UInt32(optionKey))
            ]
        )
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Escape")
    }

    func test_open_user_shortcuts_file_retries_after_initial_open_failure() async throws {
        let diagnosticsStore = DiagnosticsStore()
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let userShortcutsURL = rootURL.appendingPathComponent("shortcuts.user.json")
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        let reloadCoordinator = TestReloadCoordinator(userURL: userShortcutsURL)
        var openAttempts = 0

        let environment = AppEnvironment(
            diagnosticsStore: diagnosticsStore,
            searchViewModel: SearchViewModel(index: SearchIndex(documents: [])),
            appSettingsStore: SequencedAppSettingsProvider(results: [.success(.default)]),
            reloadCoordinator: reloadCoordinator,
            searchPanelController: TestSearchPanelController(),
            hotkeyManager: HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: TestGlobalHotkeyRegistrar()),
            userOverrideWatcher: TestFileWatcher(),
            settingsWatcher: TestFileWatcher(),
            urlOpener: { url in
                openAttempts += 1
                XCTAssertEqual(url, userShortcutsURL)
                return openAttempts > 1
            },
            alertPresenter: { _, _ in }
        )

        defer {
            try? FileManager.default.removeItem(at: rootURL)
        }

        try await environment.openUserShortcutsFileForTesting()

        XCTAssertEqual(openAttempts, 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: userShortcutsURL.path))
        XCTAssertFalse(diagnosticsStore.contains("failed to open user shortcuts file"))
    }

    func test_search_hotkey_callback_records_search_specific_diagnostics() async throws {
        let diagnosticsStore = DiagnosticsStore()
        let searchRegistrar = TestGlobalHotkeyRegistrar()
        let quickActionsRegistrar = TestGlobalHotkeyRegistrar()
        let searchPanelController = TrackingSearchPanelController()
        let environment = AppEnvironment(
            diagnosticsStore: diagnosticsStore,
            searchViewModel: SearchViewModel(index: SearchIndex(documents: [])),
            appSettingsStore: SequencedAppSettingsProvider(
                results: [
                    .success(
                        AppSettings(
                            toggleHotkey: "Control+Shift+Space",
                            quickActionsHotkey: "Control+Option+Space"
                        )
                    )
                ]
            ),
            reloadCoordinator: TestReloadCoordinator(),
            searchPanelController: searchPanelController,
            hotkeyManager: HotkeyManager(
                diagnosticsStore: diagnosticsStore,
                registrar: searchRegistrar
            ),
            quickActionsPanelController: TestQuickActionsPanelController(),
            quickActionsHotkeyManager: HotkeyManager(
                diagnosticsStore: diagnosticsStore,
                registrar: quickActionsRegistrar
            ),
            userOverrideWatcher: TestFileWatcher(),
            settingsWatcher: TestFileWatcher(),
            alertPresenter: { _, _ in }
        )

        try environment.configureInitialHotkeyForTesting()
        searchRegistrar.simulateHotkeyPress("Control+Shift+Space")
        await Task.yield()

        XCTAssertEqual(searchPanelController.toggleCallCount, 1)
        XCTAssertTrue(diagnosticsStore.contains("search hotkey callback fired"))
        XCTAssertTrue(diagnosticsStore.contains("search panel toggle result: shown"))
    }

}

@MainActor
private func makeEnvironment(
    diagnosticsStore: DiagnosticsStore,
    settingsProvider: some AppSettingsProviding,
    hotkeyManager: HotkeyManager,
    quickActionsHotkeyManager: HotkeyManager? = nil,
    reloadCoordinator: some SearchIndexReloadCoordinating = TestReloadCoordinator()
) -> AppEnvironment {
    AppEnvironment(
        diagnosticsStore: diagnosticsStore,
        searchViewModel: SearchViewModel(index: SearchIndex(documents: [])),
        appSettingsStore: settingsProvider,
        reloadCoordinator: reloadCoordinator,
        searchPanelController: TestSearchPanelController(),
        hotkeyManager: hotkeyManager,
        quickActionsPanelController: TestQuickActionsPanelController(),
        quickActionsHotkeyManager: quickActionsHotkeyManager ?? HotkeyManager(
            diagnosticsStore: diagnosticsStore,
            registrar: TestGlobalHotkeyRegistrar()
        ),
        userOverrideWatcher: TestFileWatcher(),
        settingsWatcher: TestFileWatcher(),
        alertPresenter: { _, _ in }
    )
}

private struct TestFailure: LocalizedError {
    let message: String

    var errorDescription: String? {
        message
    }
}

private final class TestSearchPanelController: SearchPanelControlling {
    func toggle() -> Bool {
        true
    }
}

private final class TrackingSearchPanelController: SearchPanelControlling {
    private(set) var toggleCallCount = 0
    var nextToggleResult = true

    func toggle() -> Bool {
        toggleCallCount += 1
        return nextToggleResult
    }
}

private final class TestQuickActionsPanelController: QuickActionsPanelControlling {
    func toggle() -> Bool {
        true
    }
}

private final class SequencedAppSettingsProvider: AppSettingsProviding {
    private var results: [Result<AppSettings, Error>]
    private let url = URL(fileURLWithPath: "/tmp/settings.json")

    init(results: [Result<AppSettings, Error>]) {
        self.results = results
    }

    func settingsURL() -> URL {
        url
    }

    func load() throws -> AppSettings {
        guard !results.isEmpty else {
            return .default
        }

        return try results.removeFirst().get()
    }

    func loadUnvalidated() throws -> AppSettings {
        try load()
    }
}

private final class TestReloadCoordinator: SearchIndexReloadCoordinating {
    var initialLoadCallCount = 0
    var reloadCallCount = 0
    var loadInitialError: Error?
    var reloadError: Error?
    private let userURL: URL

    init(userURL: URL = URL(fileURLWithPath: "/tmp/shortcuts.user.json")) {
        self.userURL = userURL
    }

    func userOverrideURL() async -> URL {
        userURL
    }

    func loadInitialIndex() async throws {
        initialLoadCallCount += 1
        if let loadInitialError {
            throw loadInitialError
        }
    }

    func ensureUserOverrideFileExists() async throws -> URL {
        let directoryURL = userURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: userURL.path) {
            try Data("[]".utf8).write(to: userURL, options: .atomic)
        }
        return userURL
    }

    func reloadKeepingLastValid() async throws {
        reloadCallCount += 1
        if let reloadError {
            throw reloadError
        }
    }
}

private final class TestFileWatcher: FileWatching {
    private(set) var watchedURL: URL?
    private(set) var onChange: (@Sendable () -> Void)?

    func start(url: URL, onChange: @escaping @Sendable () -> Void) {
        watchedURL = url
        self.onChange = onChange
    }

    func stop() {}
}

private final class TestGlobalHotkeyRegistrar: GlobalHotkeyRegistering {
    struct Attempt: Equatable, Hashable {
        let keyCode: UInt32
        let modifiers: UInt32
    }

    struct RegistrarFailure: Equatable {
        let status: OSStatus
    }

    private(set) var attempts: [Attempt] = []
    private(set) var unregisteredTokens: [UUID] = []
    private let failuresByHotkey: [String: RegistrarFailure]
    private var failureByAttempt: [Attempt: RegistrarFailure] = [:]
    private var handler: ((String) -> Void)?

    init(failuresByHotkey: [String: RegistrarFailure] = [:]) {
        self.failuresByHotkey = failuresByHotkey
    }

    func installHandler(_ handler: @escaping (String) -> Void) throws {
        self.handler = handler
    }

    func register(
        hotkeyString: String,
        keyCode: UInt32,
        modifiers: UInt32
    ) throws -> GlobalHotkeyRegistrationToken {
        let attempt = Attempt(keyCode: keyCode, modifiers: modifiers)
        attempts.append(attempt)

        if let failure = failuresByHotkey[hotkeyString] ?? failureByAttempt[attempt] {
            throw HotkeyRegistrarError.registrationFailed(failure.status, hotkeyString)
        }

        let tokenID = UUID()
        return GlobalHotkeyRegistrationToken(id: tokenID) { [weak self] in
            self?.unregisteredTokens.append(tokenID)
        }
    }

    func simulateHotkeyPress(_ hotkeyString: String) {
        handler?(hotkeyString)
    }
}

final class UserOverrideWatcherIntegrationTests: XCTestCase {
    func test_watchers_on_same_directory_only_fire_for_their_target_files() throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let settingsURL = rootURL.appendingPathComponent("settings.json")
        let userShortcutsURL = rootURL.appendingPathComponent("shortcuts.user.json")
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(#"{"toggleHotkey":"Option+Space"}"#.utf8).write(to: settingsURL)
        try Data("[]".utf8).write(to: userShortcutsURL)

        let settingsWatcher = UserOverrideWatcher()
        let shortcutsWatcher = UserOverrideWatcher()

        let settingsChanged = expectation(description: "settings watcher fires")
        let shortcutsShouldStayQuiet = expectation(description: "shortcuts watcher stays quiet")
        shortcutsShouldStayQuiet.isInverted = true

        settingsWatcher.start(url: settingsURL) {
            settingsChanged.fulfill()
        }
        shortcutsWatcher.start(url: userShortcutsURL) {
            shortcutsShouldStayQuiet.fulfill()
        }

        try Data(#"{"toggleHotkey":"Option+Escape"}"#.utf8).write(to: settingsURL, options: .atomic)

        wait(for: [settingsChanged, shortcutsShouldStayQuiet], timeout: 2.0)

        settingsWatcher.stop()
        shortcutsWatcher.stop()
        try? FileManager.default.removeItem(at: rootURL)
    }

    func test_restarting_same_watcher_keeps_new_target_active_and_filtered() throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let firstURL = rootURL.appendingPathComponent("settings.json")
        let secondURL = rootURL.appendingPathComponent("shortcuts.user.json")
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(#"{"toggleHotkey":"Option+Space"}"#.utf8).write(to: firstURL)
        try Data("[]".utf8).write(to: secondURL)

        let watcher = UserOverrideWatcher()
        let secondChanged = expectation(description: "new target watcher fires")
        let firstShouldStayQuiet = expectation(description: "old target stays quiet after restart")
        firstShouldStayQuiet.isInverted = true
        var callbackCount = 0

        watcher.start(url: firstURL) {
            // no-op; this watcher gets replaced immediately.
        }
        watcher.start(url: secondURL) {
            callbackCount += 1
            if callbackCount == 1 {
                secondChanged.fulfill()
            } else {
                firstShouldStayQuiet.fulfill()
            }
        }

        try Data(#"[{"id":"changed"}]"#.utf8).write(to: secondURL, options: .atomic)
        wait(for: [secondChanged], timeout: 2.0)

        try Data(#"{"toggleHotkey":"Option+Escape"}"#.utf8).write(to: firstURL, options: .atomic)
        wait(for: [firstShouldStayQuiet], timeout: 1.0)

        watcher.stop()
        try? FileManager.default.removeItem(at: rootURL)
    }

    func test_stop_during_debounce_cancels_pending_reload_callback() throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let settingsURL = rootURL.appendingPathComponent("settings.json")
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(#"{"toggleHotkey":"Option+Space"}"#.utf8).write(to: settingsURL)

        let watcher = UserOverrideWatcher()
        let callbackShouldStayQuiet = expectation(description: "callback should stay quiet after stop")
        callbackShouldStayQuiet.isInverted = true

        watcher.start(url: settingsURL) {
            callbackShouldStayQuiet.fulfill()
        }

        try Data(#"{"toggleHotkey":"Option+Escape"}"#.utf8).write(to: settingsURL, options: .atomic)
        watcher.stop()

        wait(for: [callbackShouldStayQuiet], timeout: 0.8)
        try? FileManager.default.removeItem(at: rootURL)
    }

    func test_concurrent_lifecycle_calls_keep_latest_target_active() throws {
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let firstURL = rootURL.appendingPathComponent("settings.json")
        let secondURL = rootURL.appendingPathComponent("shortcuts.user.json")
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try Data(#"{"toggleHotkey":"Option+Space"}"#.utf8).write(to: firstURL)
        try Data("[]".utf8).write(to: secondURL)

        let watcher = UserOverrideWatcher()
        let staleFirstWatcherFired = expectation(description: "stale first watcher should stay quiet")
        staleFirstWatcherFired.isInverted = true

        let group = DispatchGroup()
        for _ in 0..<40 {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                watcher.start(url: firstURL) {
                    staleFirstWatcherFired.fulfill()
                }
                group.leave()
            }
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                watcher.stop()
                group.leave()
            }
        }
        group.wait()

        let latestTargetChanged = expectation(description: "latest target watcher fires")
        watcher.start(url: secondURL) {
            latestTargetChanged.fulfill()
        }

        try Data(#"[{"id":"latest"}]"#.utf8).write(to: secondURL, options: .atomic)
        wait(for: [latestTargetChanged], timeout: 2.0)

        try Data(#"{"toggleHotkey":"Option+Escape"}"#.utf8).write(to: firstURL, options: .atomic)
        wait(for: [staleFirstWatcherFired], timeout: 1.0)

        watcher.stop()
        try? FileManager.default.removeItem(at: rootURL)
    }

}

@MainActor
final class CarbonHotkeyRoutingStateTests: XCTestCase {
    func test_unknown_hotkey_id_returns_event_not_handled() {
        let routingState = CarbonHotkeyRoutingState()
        routingState.installHandler { _ in }

        let status = routingState.handleEvent(hotkeyID: 999)

        XCTAssertEqual(status, OSStatus(eventNotHandledErr))
    }

    func test_known_hotkey_id_invokes_handler_and_returns_no_err() {
        let routingState = CarbonHotkeyRoutingState()
        let expectation = expectation(description: "hotkey handler invoked")
        routingState.installHandler { hotkeyString in
            XCTAssertEqual(hotkeyString, "Control+Shift+Space")
            expectation.fulfill()
        }
        routingState.store(hotkeyString: "Control+Shift+Space", for: 42)

        let status = routingState.handleEvent(hotkeyID: 42)

        XCTAssertEqual(status, noErr)
        wait(for: [expectation], timeout: 1.0)
    }

    func test_unknown_id_does_not_block_another_router_from_handling_same_event() {
        let firstRouter = CarbonHotkeyRoutingState()
        let secondRouter = CarbonHotkeyRoutingState()
        var deliveredHotkey: String?
        firstRouter.installHandler { hotkeyString in
            deliveredHotkey = hotkeyString
        }
        firstRouter.store(hotkeyString: "Control+Shift+Space", for: 1)
        secondRouter.installHandler { _ in
            XCTFail("second router should not handle the first router's hotkey")
        }

        let firstStatus = secondRouter.handleEvent(hotkeyID: 1)
        let secondStatus = firstRouter.handleEvent(hotkeyID: 1)

        XCTAssertEqual(firstStatus, OSStatus(eventNotHandledErr))
        XCTAssertEqual(secondStatus, noErr)
        XCTAssertEqual(deliveredHotkey, "Control+Shift+Space")
    }
}

private final class FileBackedAppSettingsProvider: AppSettingsProviding {
    private let url: URL

    init(url: URL) {
        self.url = url
    }

    func settingsURL() -> URL {
        url
    }

    func load() throws -> AppSettings {
        let settings = try loadUnvalidated()

        do {
            _ = try settings.validatedToggleHotkey()
            _ = try settings.validatedQuickActionsHotkey()
        } catch let validationError as AppSettingsValidationError {
            switch validationError {
            case .invalidToggleHotkey(let value):
                throw AppSettingsStoreError.invalidToggleHotkey(value)
            case .invalidQuickActionsHotkey(let value):
                throw AppSettingsStoreError.invalidQuickActionsHotkey(value)
            }
        }

        return settings
    }

    func loadUnvalidated() throws -> AppSettings {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw AppSettingsStoreError.readFailed(
                "failed to read settings at \(url.path): \(error.localizedDescription)"
            )
        }

        let settings: AppSettings
        do {
            return try JSONDecoder().decode(AppSettings.self, from: data)
        } catch {
            throw AppSettingsStoreError.invalidJSON(
                "invalid JSON in \(url.path): \(error.localizedDescription)"
            )
        }
    }
}
