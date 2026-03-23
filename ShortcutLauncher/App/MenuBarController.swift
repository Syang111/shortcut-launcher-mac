import AppKit

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let actionHandler = MenuBarActionHandler()

    func makeStatusItem(
        open: @escaping () -> Void,
        openUserShortcuts: @escaping () -> Void,
        openSettingsFile: @escaping () -> Void,
        diagnostics: @escaping () -> Void
    ) {
        configureHandlers(
            open: open,
            openUserShortcuts: openUserShortcuts,
            openSettingsFile: openSettingsFile,
            diagnostics: diagnostics,
            quit: { NSApp.terminate(nil) }
        )

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.title = "⌘"
        statusItem.menu = makeMenu()
        self.statusItem = statusItem
    }

    func makeMenuForTesting(
        open: @escaping () -> Void,
        openUserShortcuts: @escaping () -> Void,
        openSettingsFile: @escaping () -> Void,
        diagnostics: @escaping () -> Void,
        quit: @escaping () -> Void
    ) -> NSMenu {
        configureHandlers(
            open: open,
            openUserShortcuts: openUserShortcuts,
            openSettingsFile: openSettingsFile,
            diagnostics: diagnostics,
            quit: quit
        )
        return makeMenu()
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

        let openUserShortcutsItem = NSMenuItem(
            title: "Open User Shortcuts",
            action: #selector(MenuBarActionHandler.openUserShortcuts),
            keyEquivalent: ""
        )
        openUserShortcutsItem.target = actionHandler
        menu.addItem(openUserShortcutsItem)

        let openSettingsFileItem = NSMenuItem(
            title: "Open Settings File",
            action: #selector(MenuBarActionHandler.openSettingsFile),
            keyEquivalent: ""
        )
        openSettingsFileItem.target = actionHandler
        menu.addItem(openSettingsFileItem)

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

    private func configureHandlers(
        open: @escaping () -> Void,
        openUserShortcuts: @escaping () -> Void,
        openSettingsFile: @escaping () -> Void,
        diagnostics: @escaping () -> Void,
        quit: @escaping () -> Void
    ) {
        actionHandler.onOpen = open
        actionHandler.onOpenUserShortcuts = openUserShortcuts
        actionHandler.onOpenSettingsFile = openSettingsFile
        actionHandler.onDiagnostics = diagnostics
        actionHandler.onQuit = quit
    }
}

@MainActor
final class MenuBarActionHandler: NSObject {
    var onOpen: (() -> Void)?
    var onOpenUserShortcuts: (() -> Void)?
    var onOpenSettingsFile: (() -> Void)?
    var onDiagnostics: (() -> Void)?
    var onQuit: (() -> Void)?

    @objc func openSearch() {
        onOpen?()
    }

    @objc func openUserShortcuts() {
        onOpenUserShortcuts?()
    }

    @objc func openSettingsFile() {
        onOpenSettingsFile?()
    }

    @objc func showDiagnostics() {
        onDiagnostics?()
    }

    @objc func quit() {
        onQuit?()
    }
}
