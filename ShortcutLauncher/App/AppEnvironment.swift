import AppKit
import Combine

@MainActor
final class AppEnvironment: ObservableObject {
    let diagnosticsStore: DiagnosticsStore
    let searchViewModel: SearchViewModel

    private let appSettingsStore: AppSettingsProviding
    private let reloadCoordinator: SearchIndexReloadCoordinating
    private let menuBarController: MenuBarController
    private let searchPanelController: SearchPanelControlling
    private let hotkeyManager: HotkeyManager
    private let userOverrideWatcher: FileWatching
    private let settingsWatcher: FileWatching
    private let fileManager: FileManager
    private let urlOpener: @MainActor (URL) -> Bool
    private let alertPresenter: @MainActor (String, String) -> Void

    init(
        diagnosticsStore: DiagnosticsStore? = nil,
        searchViewModel: SearchViewModel? = nil,
        appSettingsStore: AppSettingsProviding? = nil,
        reloadCoordinator: SearchIndexReloadCoordinating? = nil,
        menuBarController: MenuBarController? = nil,
        searchPanelController: SearchPanelControlling? = nil,
        hotkeyManager: HotkeyManager? = nil,
        userOverrideWatcher: FileWatching = UserOverrideWatcher(),
        settingsWatcher: FileWatching = UserOverrideWatcher(),
        fileManager: FileManager = .default,
        urlOpener: @escaping @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) },
        alertPresenter: @escaping @MainActor (String, String) -> Void = AppEnvironment.presentSystemAlert
    ) {
        let resolvedDiagnosticsStore = diagnosticsStore ?? DiagnosticsStore()
        let resolvedSearchViewModel = searchViewModel ?? SearchViewModel(index: SearchIndex(documents: []))

        self.diagnosticsStore = resolvedDiagnosticsStore
        self.searchViewModel = resolvedSearchViewModel

        let resolvedSearchPanelController = searchPanelController ?? SearchPanelController(viewModel: resolvedSearchViewModel)
        let resolvedReloadCoordinator: SearchIndexReloadCoordinating
        if let reloadCoordinator {
            resolvedReloadCoordinator = reloadCoordinator
        } else {
            let repository = ShortcutRepository(diagnosticsStore: resolvedDiagnosticsStore)
            resolvedReloadCoordinator = ReloadCoordinator(repository: repository, viewModel: resolvedSearchViewModel)
        }

        self.appSettingsStore = appSettingsStore ?? AppSettingsStore()
        self.reloadCoordinator = resolvedReloadCoordinator
        self.menuBarController = menuBarController ?? MenuBarController()
        self.searchPanelController = resolvedSearchPanelController
        self.hotkeyManager = hotkeyManager ?? HotkeyManager(diagnosticsStore: resolvedDiagnosticsStore)
        self.userOverrideWatcher = userOverrideWatcher
        self.settingsWatcher = settingsWatcher
        self.fileManager = fileManager
        self.urlOpener = urlOpener
        self.alertPresenter = alertPresenter
    }

    func start() {
        menuBarController.makeStatusItem(
            open: { [weak self] in
                _ = self?.searchPanelController.toggle()
            },
            openUserShortcuts: { [weak self] in
                self?.openUserShortcutsFileFromMenu()
            },
            openSettingsFile: { [weak self] in
                self?.openSettingsFileFromMenu()
            },
            diagnostics: { [weak self] in
                self?.presentDiagnosticsAlert()
            }
        )

        do {
            try configureInitialHotkeyForTesting()
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: error.localizedDescription)
            )
            presentAlert(title: "Hotkey Unavailable", message: error.localizedDescription)
        }

        settingsWatcher.start(url: appSettingsStore.settingsURL()) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else {
                    return
                }

                do {
                    try self.reloadHotkeyFromSettingsForTesting()
                } catch {
                    self.diagnosticsStore.record(
                        DiagnosticEntry(level: .error, message: error.localizedDescription)
                    )
                    self.presentAlert(title: "Hotkey Unavailable", message: error.localizedDescription)
                }
            }
        }

        Task {
            await loadInitialIndex()
        }
    }

    func configureInitialHotkeyForTesting() throws {
        try applySettingsHotkey(loadFailureLabel: "failed to load settings", shouldFallbackOnLoadFailure: true)
    }

    func reloadHotkeyFromSettingsForTesting() throws {
        try applySettingsHotkey(loadFailureLabel: "failed to reload settings", shouldFallbackOnLoadFailure: false)
    }

    func reloadUserOverridesForTesting() async {
        await reloadUserOverrides()
    }

    func openUserShortcutsFileForTesting() async throws {
        let ensuredURL = try await reloadCoordinator.ensureUserOverrideFileExists()
        try canonicalizeUserShortcutFile(at: ensuredURL)
        try await openFileWithRetry(ensuredURL)
    }

    private func applySettingsHotkey(
        loadFailureLabel: String,
        shouldFallbackOnLoadFailure: Bool
    ) throws {
        let preferredHotkey: String

        do {
            preferredHotkey = try appSettingsStore.load().toggleHotkey
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: "\(loadFailureLabel): \(error.localizedDescription)")
            )

            guard shouldFallbackOnLoadFailure else {
                return
            }

            try registerHotkey(preferredHotkey: AppSettings.fallbackToggleHotkey)
            return
        }

        try registerHotkey(preferredHotkey: preferredHotkey)
    }

    private func registerHotkey(preferredHotkey: String) throws {
        let outcome = try hotkeyManager.registerToggle(
            preferredHotkey: preferredHotkey,
            fallbackHotkey: AppSettings.fallbackToggleHotkey
        ) { [weak self] in
            self?.searchPanelController.toggle() ?? false
        }

        guard outcome.activeHotkey == nil else {
            return
        }

        let attemptedHotkeys = outcome.attemptedHotkeys.joined(separator: ", ")
        presentAlert(
            title: "Hotkey Unavailable",
            message: attemptedHotkeys.isEmpty
                ? "No global hotkey is active."
                : "No global hotkey is active. Attempts: \(attemptedHotkeys)"
        )
    }

    private func loadInitialIndex() async {
        do {
            try await reloadCoordinator.loadInitialIndex()
            let userOverrideURL = await reloadCoordinator.userOverrideURL()
            userOverrideWatcher.start(url: userOverrideURL) { [weak self] in
                Task { @MainActor [weak self] in
                    await self?.reloadUserOverrides()
                }
            }
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: "failed to load shortcuts: \(error.localizedDescription)")
            )
        }
    }

    private func reloadUserOverrides() async {
        do {
            try await reloadCoordinator.reloadKeepingLastValid()
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: "failed to reload user overrides: \(error.localizedDescription)")
            )
        }
    }

    private func presentDiagnosticsAlert() {
        let entries = diagnosticsStore.entries
        let details = entries.suffix(8).map(\.message).joined(separator: "\n")
        presentAlert(
            title: "Diagnostics",
            message: details.isEmpty ? "No diagnostics recorded yet." : details
        )
    }

    private func presentAlert(title: String, message: String) {
        alertPresenter(title, message)
    }

    private func openSettingsFileFromMenu() {
        do {
            let settingsURL = try ensureFileExists(
                at: appSettingsStore.settingsURL(),
                defaultContents: try JSONEncoder().encode(AppSettings.default)
            )
            guard urlOpener(settingsURL) else {
                throw AppEnvironmentError.openFailed(settingsURL.path)
            }
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: "failed to open settings file: \(error.localizedDescription)")
            )
            presentAlert(
                title: "Open Settings File Failed",
                message: error.localizedDescription
            )
        }
    }

    private func openUserShortcutsFileFromMenu() {
        Task { @MainActor [weak self] in
            guard let self else {
                return
            }

            do {
                try await self.openUserShortcutsFileForTesting()
            } catch {
                self.diagnosticsStore.record(
                    DiagnosticEntry(level: .error, message: "failed to open user shortcuts file: \(error.localizedDescription)")
                )
                self.presentAlert(
                    title: "Open User Shortcuts Failed",
                    message: error.localizedDescription
                )
            }
        }
    }

    private func canonicalizeUserShortcutFile(at url: URL) throws {
        guard fileManager.fileExists(atPath: url.path) else {
            return
        }

        let data = try Data(contentsOf: url)
        guard let records = try? JSONDecoder().decode([ShortcutRecordDTO].self, from: data) else {
            return
        }

        let normalized = records.map { record in
            CanonicalUserShortcutRecord(
                app: record.app,
                action: record.action,
                shortcut: record.shortcut,
                hints: record.hints ?? record.tokens
            )
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let normalizedData = try encoder.encode(normalized)

        if normalizedData != data {
            try normalizedData.write(to: url, options: .atomic)
        }
    }

    private func ensureFileExists(at url: URL, defaultContents: Data) throws -> URL {
        let directoryURL = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        if !fileManager.fileExists(atPath: url.path) {
            try defaultContents.write(to: url, options: .atomic)
        }
        return url
    }

    private func openFileWithRetry(_ url: URL, retriesRemaining: Int = 2) async throws {
        if urlOpener(url) {
            return
        }

        guard retriesRemaining > 0, fileManager.fileExists(atPath: url.path) else {
            throw AppEnvironmentError.openFailed(url.path)
        }

        try await Task.sleep(nanoseconds: 150_000_000)
        try await openFileWithRetry(url, retriesRemaining: retriesRemaining - 1)
    }

    private static func presentSystemAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

private struct CanonicalUserShortcutRecord: Codable {
    let app: String
    let action: String
    let shortcut: String
    let hints: [String]?
}

private enum AppEnvironmentError: LocalizedError {
    case openFailed(String)

    var errorDescription: String? {
        switch self {
        case .openFailed(let path):
            return "failed to open \(path)"
        }
    }
}
