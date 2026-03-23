import Carbon
import Foundation
import XCTest
@testable import ShortcutLauncher

@MainActor
final class HotkeyManagerTests: XCTestCase {
    func test_startup_default_attempts_control_space_not_option_space() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(results: [.success(.default)]),
            hotkeyManager: manager
        )

        try environment.configureInitialHotkeyForTesting()

        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Space)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(controlKey)])
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Control+Space")
    }

    func test_invalid_settings_preserve_previously_working_hotkey() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [
                    .success(AppSettings(toggleHotkey: "Option+Escape")),
                    .failure(AppSettingsStoreError.invalidJSON("invalid JSON in settings.json"))
                ]
            ),
            hotkeyManager: manager
        )

        try environment.configureInitialHotkeyForTesting()
        try environment.reloadHotkeyFromSettingsForTesting()

        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Escape)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(optionKey)])
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Escape")
        XCTAssertTrue(diagnosticsStore.contains("failed to reload settings"))
    }

    func test_invalid_settings_records_diagnostics_before_startup_fallback() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [.failure(AppSettingsStoreError.invalidJSON("invalid JSON in settings.json"))]
            ),
            hotkeyManager: manager
        )

        try environment.configureInitialHotkeyForTesting()

        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Space)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(controlKey)])
        XCTAssertTrue(diagnosticsStore.contains("failed to load settings"))
        XCTAssertEqual(diagnosticsStore.entries.first?.level, .error)
    }

    func test_when_configured_and_fallback_registration_fail_no_hotkey_remains_active() throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar(
            failuresByHotkey: [
                "Option+Escape": TestGlobalHotkeyRegistrar.RegistrarFailure(status: -987),
                "Control+Space": TestGlobalHotkeyRegistrar.RegistrarFailure(status: -988)
            ]
        )
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)

        let outcome = try manager.registerToggle(
            preferredHotkey: "Option+Escape",
            fallbackHotkey: AppSettings.fallbackToggleHotkey,
            handler: { true }
        )

        XCTAssertNil(outcome.activeHotkey)
        XCTAssertEqual(outcome.attemptedHotkeys, ["Option+Escape", "Control+Space"])
        XCTAssertNil(manager.activeHotkeyStringForTesting)
        XCTAssertTrue(diagnosticsStore.contains("Option+Escape"))
        XCTAssertTrue(diagnosticsStore.contains("Control+Space"))
    }

    func test_settings_and_shortcut_reload_fail_independently_without_blocking_each_other() async throws {
        let diagnosticsStore = DiagnosticsStore()
        let registrar = TestGlobalHotkeyRegistrar()
        let manager = HotkeyManager(diagnosticsStore: diagnosticsStore, registrar: registrar)
        let reloadCoordinator = TestReloadCoordinator()
        reloadCoordinator.reloadError = TestFailure(message: "shortcut reload failed")

        let environment = makeEnvironment(
            diagnosticsStore: diagnosticsStore,
            settingsProvider: SequencedAppSettingsProvider(
                results: [
                    .success(.default),
                    .failure(AppSettingsStoreError.invalidJSON("invalid JSON in settings.json")),
                    .success(AppSettings(toggleHotkey: "Option+Escape"))
                ]
            ),
            hotkeyManager: manager,
            reloadCoordinator: reloadCoordinator
        )

        try environment.configureInitialHotkeyForTesting()
        try environment.reloadHotkeyFromSettingsForTesting()
        await environment.reloadUserOverridesForTesting()
        try environment.reloadHotkeyFromSettingsForTesting()

        XCTAssertTrue(diagnosticsStore.contains("failed to reload settings"))
        XCTAssertTrue(diagnosticsStore.contains("failed to reload user overrides"))
        XCTAssertEqual(registrar.attempts.map(\.keyCode), [UInt32(kVK_Space), UInt32(kVK_Escape)])
        XCTAssertEqual(registrar.attempts.map(\.modifiers), [UInt32(controlKey), UInt32(optionKey)])
        XCTAssertEqual(reloadCoordinator.reloadCallCount, 1)
        XCTAssertEqual(manager.activeHotkeyStringForTesting, "Option+Escape")
    }

    private func makeEnvironment(
        diagnosticsStore: DiagnosticsStore,
        settingsProvider: some AppSettingsProviding,
        hotkeyManager: HotkeyManager,
        reloadCoordinator: some SearchIndexReloadCoordinating = TestReloadCoordinator()
    ) -> AppEnvironment {
        AppEnvironment(
            diagnosticsStore: diagnosticsStore,
            searchViewModel: SearchViewModel(index: SearchIndex(documents: [])),
            appSettingsStore: settingsProvider,
            reloadCoordinator: reloadCoordinator,
            searchPanelController: TestSearchPanelController(),
            hotkeyManager: hotkeyManager,
            userOverrideWatcher: TestFileWatcher(),
            settingsWatcher: TestFileWatcher(),
            alertPresenter: { _, _ in }
        )
    }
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
}

private final class TestReloadCoordinator: SearchIndexReloadCoordinating {
    var initialLoadCallCount = 0
    var reloadCallCount = 0
    var loadInitialError: Error?
    var reloadError: Error?
    private let userURL = URL(fileURLWithPath: "/tmp/shortcuts.user.json")

    func userOverrideURL() async -> URL {
        userURL
    }

    func loadInitialIndex() async throws {
        initialLoadCallCount += 1
        if let loadInitialError {
            throw loadInitialError
        }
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
    private var handler: (() -> Void)?

    init(failuresByHotkey: [String: RegistrarFailure] = [:]) {
        self.failuresByHotkey = failuresByHotkey
    }

    func installHandler(_ handler: @escaping () -> Void) throws {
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
}
