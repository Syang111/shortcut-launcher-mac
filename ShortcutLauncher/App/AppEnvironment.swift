import AppKit
import Combine

@MainActor
final class AppEnvironment: ObservableObject {
    let diagnosticsStore = DiagnosticsStore()
    let searchViewModel = SearchViewModel(index: SearchIndex(documents: []))

    private lazy var repository = ShortcutRepository(diagnosticsStore: diagnosticsStore)
    private lazy var menuBarController = MenuBarController()
    private lazy var searchPanelController = SearchPanelController(viewModel: searchViewModel)
    private lazy var hotkeyManager = HotkeyManager(diagnosticsStore: diagnosticsStore)

    func start() {
        menuBarController.makeStatusItem(
            open: { [weak self] in
                self?.searchPanelController.toggle()
            },
            diagnostics: { [weak self] in
                self?.presentDiagnosticsAlert()
            }
        )

        do {
            try hotkeyManager.registerToggle { [weak self] in
                self?.searchPanelController.toggle() ?? false
            }
        } catch let error as HotkeyManager.Error {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: error.diagnosticMessage)
            )
            presentAlert(
                title: "Hotkey Unavailable",
                message: error.diagnosticMessage
            )
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: error.localizedDescription)
            )
        }

        Task {
            await loadInitialIndex()
        }
    }

    private func loadInitialIndex() async {
        do {
            let records = try await repository.load()
            let index = try SearchIndex(records: records)
            searchViewModel.applyReload(newIndex: index)
        } catch {
            diagnosticsStore.record(
                DiagnosticEntry(level: .error, message: "failed to load shortcuts: \(error.localizedDescription)")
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
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
