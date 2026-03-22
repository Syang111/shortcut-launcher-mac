import AppKit

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let actionHandler = MenuBarActionHandler()

    func makeStatusItem(open: @escaping () -> Void, diagnostics: @escaping () -> Void) {
        actionHandler.onOpen = open
        actionHandler.onDiagnostics = diagnostics
        actionHandler.onQuit = {
            NSApp.terminate(nil)
        }

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.title = "⌘"
        statusItem.menu = makeMenu()
        self.statusItem = statusItem
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()

        let openItem = NSMenuItem(
            title: "Open Search",
            action: #selector(MenuBarActionHandler.openSearch),
            keyEquivalent: ""
        )
        openItem.target = actionHandler
        menu.addItem(openItem)

        let diagnosticsItem = NSMenuItem(
            title: "Diagnostics",
            action: #selector(MenuBarActionHandler.showDiagnostics),
            keyEquivalent: ""
        )
        diagnosticsItem.target = actionHandler
        menu.addItem(diagnosticsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit",
            action: #selector(MenuBarActionHandler.quit),
            keyEquivalent: "q"
        )
        quitItem.target = actionHandler
        menu.addItem(quitItem)

        return menu
    }
}

@MainActor
private final class MenuBarActionHandler: NSObject {
    var onOpen: (() -> Void)?
    var onDiagnostics: (() -> Void)?
    var onQuit: (() -> Void)?

    @objc func openSearch() {
        onOpen?()
    }

    @objc func showDiagnostics() {
        onDiagnostics?()
    }

    @objc func quit() {
        onQuit?()
    }
}
