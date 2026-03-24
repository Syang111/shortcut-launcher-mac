import Carbon
import XCTest
@testable import ShortcutLauncher

@MainActor
final class QuickActionsPanelControllerTests: XCTestCase {
    func test_panel_uses_borderless_key_capable_surface() {
        let controller = makeController()
        let panel = controller.panelForTesting

        XCTAssertTrue(panel.styleMask.contains(.borderless))
        XCTAssertTrue(panel.canBecomeKey)
        XCTAssertTrue(panel.canBecomeMain)
        XCTAssertEqual(panel.backgroundColor, .clear)
        XCTAssertFalse(panel.isOpaque)
    }

    func test_down_arrow_moves_selection() {
        let controller = makeController()

        XCTAssertTrue(controller.handleKeyDownForTesting(keyCode: UInt16(kVK_DownArrow)))

        XCTAssertEqual(controller.selectedIDForTesting, QuickActionID.openUserShortcuts.rawValue)
    }

    func test_up_arrow_moves_selection() {
        let controller = makeController()
        _ = controller.handleKeyDownForTesting(keyCode: UInt16(kVK_DownArrow))

        XCTAssertTrue(controller.handleKeyDownForTesting(keyCode: UInt16(kVK_UpArrow)))

        XCTAssertEqual(controller.selectedIDForTesting, QuickActionID.openSearch.rawValue)
    }

    func test_return_executes_selected_action() {
        let expectation = XCTestExpectation(description: "perform selected quick action")
        let actions = [
            QuickActionItem(id: .openSearch, title: "Open Search"),
            QuickActionItem(id: .openUserShortcuts, title: "Open User Shortcuts") {
                expectation.fulfill()
            }
        ]
        let controller = QuickActionsPanelController(
            viewModel: QuickActionsViewModel(actions: actions)
        )

        _ = controller.handleKeyDownForTesting(keyCode: UInt16(kVK_DownArrow))
        XCTAssertTrue(controller.handleKeyDownForTesting(keyCode: UInt16(kVK_Return)))

        wait(for: [expectation], timeout: 1.0)
    }

    func test_escape_hides_panel() {
        let controller = makeController()
        controller.show()

        XCTAssertTrue(controller.panelForTesting.isVisible)
        XCTAssertTrue(controller.handleKeyDownForTesting(keyCode: UInt16(kVK_Escape)))
        XCTAssertFalse(controller.panelForTesting.isVisible)
    }

    func test_show_sets_quick_actions_first_responder_inside_panel() {
        let controller = makeController()

        controller.show()

        XCTAssertTrue(controller.panelForTesting.isVisible)
        XCTAssertTrue(controller.panelForTesting.firstResponder === controller.panelForTesting.contentView)
    }

    func test_unhandled_key_returns_false() {
        let controller = makeController()

        XCTAssertFalse(controller.handleKeyDownForTesting(keyCode: UInt16(kVK_ANSI_A)))
        XCTAssertEqual(controller.selectedIDForTesting, QuickActionID.openSearch.rawValue)
    }

    private func makeController() -> QuickActionsPanelController {
        QuickActionsPanelController(viewModel: QuickActionsViewModel(actions: QuickActionItem.defaultItems()))
    }
}
