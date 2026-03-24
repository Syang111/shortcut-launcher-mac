import AppKit
import XCTest
@testable import ShortcutLauncher

@MainActor
final class MenuBarControllerTests: XCTestCase {
    func test_menu_order_includes_user_shortcuts_and_settings_file_entries() {
        let controller = MenuBarController()
        let menu = controller.makeMenuForTesting(
            open: {},
            openUserShortcuts: {},
            openSettingsFile: {},
            diagnostics: {},
            quit: {}
        )

        XCTAssertEqual(
            menu.items.map(\.title),
            ["Open Search", "Open User Shortcuts", "Open Settings File", "Diagnostics", "", "Quit"]
        )
    }

    func test_menu_actions_route_to_distinct_callbacks() {
        let controller = MenuBarController()
        var openCount = 0
        var openUserShortcutsCount = 0
        var openSettingsFileCount = 0
        var diagnosticsCount = 0
        var quitCount = 0

        let menu = controller.makeMenuForTesting(
            open: { openCount += 1 },
            openUserShortcuts: { openUserShortcutsCount += 1 },
            openSettingsFile: { openSettingsFileCount += 1 },
            diagnostics: { diagnosticsCount += 1 },
            quit: { quitCount += 1 }
        )

        triggerMenuItem(menu, title: "Open Search")
        triggerMenuItem(menu, title: "Open User Shortcuts")
        triggerMenuItem(menu, title: "Open Settings File")
        triggerMenuItem(menu, title: "Diagnostics")
        triggerMenuItem(menu, title: "Quit")

        XCTAssertEqual(openCount, 1)
        XCTAssertEqual(openUserShortcutsCount, 1)
        XCTAssertEqual(openSettingsFileCount, 1)
        XCTAssertEqual(diagnosticsCount, 1)
        XCTAssertEqual(quitCount, 1)
    }

    func test_quick_actions_use_same_titles_and_callbacks_as_menu_actions() {
        let controller = MenuBarController()
        var openCount = 0
        var openUserShortcutsCount = 0
        var openSettingsFileCount = 0
        var diagnosticsCount = 0
        var quitCount = 0

        let menu = controller.makeMenuForTesting(
            open: { openCount += 1 },
            openUserShortcuts: { openUserShortcutsCount += 1 },
            openSettingsFile: { openSettingsFileCount += 1 },
            diagnostics: { diagnosticsCount += 1 },
            quit: { quitCount += 1 }
        )

        let quickActions = controller.makeQuickActionsForTesting(
            open: { openCount += 1 },
            openUserShortcuts: { openUserShortcutsCount += 1 },
            openSettingsFile: { openSettingsFileCount += 1 },
            diagnostics: { diagnosticsCount += 1 },
            quit: { quitCount += 1 }
        )

        XCTAssertEqual(
            quickActions.map(\.title),
            menu.items.compactMap { $0.isSeparatorItem ? nil : $0.title }
        )

        quickActions.first(where: { $0.id == .openSearch })?.perform()
        quickActions.first(where: { $0.id == .openUserShortcuts })?.perform()
        quickActions.first(where: { $0.id == .openSettingsFile })?.perform()
        quickActions.first(where: { $0.id == .diagnostics })?.perform()
        quickActions.first(where: { $0.id == .quit })?.perform()

        XCTAssertEqual(openCount, 1)
        XCTAssertEqual(openUserShortcutsCount, 1)
        XCTAssertEqual(openSettingsFileCount, 1)
        XCTAssertEqual(diagnosticsCount, 1)
        XCTAssertEqual(quitCount, 1)
    }

    private func triggerMenuItem(
        _ menu: NSMenu,
        title: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard let index = menu.items.firstIndex(where: { $0.title == title }) else {
            XCTFail("Missing menu item '\(title)'", file: file, line: line)
            return
        }

        menu.performActionForItem(at: index)
    }
}
