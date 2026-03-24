import AppKit

private enum LauncherActionDescriptor: CaseIterable {
    case openSearch
    case openUserShortcuts
    case openSettingsFile
    case diagnostics
    case quit

    var title: String {
        switch self {
        case .openSearch:
            return "Open Search"
        case .openUserShortcuts:
            return "Open User Shortcuts"
        case .openSettingsFile:
            return "Open Settings File"
        case .diagnostics:
            return "Diagnostics"
        case .quit:
            return "Quit"
        }
    }

    var quickActionID: QuickActionID {
        switch self {
        case .openSearch:
            return .openSearch
        case .openUserShortcuts:
            return .openUserShortcuts
        case .openSettingsFile:
            return .openSettingsFile
        case .diagnostics:
            return .diagnostics
        case .quit:
            return .quit
        }
    }

    var selector: Selector {
        switch self {
        case .openSearch:
            return #selector(MenuBarActionHandler.openSearch)
        case .openUserShortcuts:
            return #selector(MenuBarActionHandler.openUserShortcuts)
        case .openSettingsFile:
            return #selector(MenuBarActionHandler.openSettingsFile)
        case .diagnostics:
            return #selector(MenuBarActionHandler.showDiagnostics)
        case .quit:
            return #selector(MenuBarActionHandler.quit)
        }
    }

    var keyEquivalent: String {
        switch self {
        case .quit:
            return "q"
        default:
            return ""
        }
    }
}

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

    func makeQuickActionsForTesting(
        open: @escaping @MainActor () -> Void,
        openUserShortcuts: @escaping @MainActor () -> Void,
        openSettingsFile: @escaping @MainActor () -> Void,
        diagnostics: @escaping @MainActor () -> Void,
        quit: @escaping @MainActor () -> Void
    ) -> [QuickActionItem] {
        makeQuickActionItems(
            open: open,
            openUserShortcuts: openUserShortcuts,
            openSettingsFile: openSettingsFile,
            diagnostics: diagnostics,
            quit: quit
        )
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        for descriptor in LauncherActionDescriptor.allCases {
            if descriptor == .quit {
                menu.addItem(.separator())
            }

            let item = NSMenuItem(
                title: descriptor.title,
                action: descriptor.selector,
                keyEquivalent: descriptor.keyEquivalent
            )
            item.target = actionHandler
            menu.addItem(item)
        }

        return menu
    }

    private func makeQuickActionItems(
        open: @escaping @MainActor () -> Void,
        openUserShortcuts: @escaping @MainActor () -> Void,
        openSettingsFile: @escaping @MainActor () -> Void,
        diagnostics: @escaping @MainActor () -> Void,
        quit: @escaping @MainActor () -> Void
    ) -> [QuickActionItem] {
        let handlers: [LauncherActionDescriptor: @MainActor () -> Void] = [
            .openSearch: open,
            .openUserShortcuts: openUserShortcuts,
            .openSettingsFile: openSettingsFile,
            .diagnostics: diagnostics,
            .quit: quit
        ]

        return LauncherActionDescriptor.allCases.map { descriptor in
            QuickActionItem(
                id: descriptor.quickActionID,
                title: descriptor.title,
                perform: handlers[descriptor] ?? {}
            )
        }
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
