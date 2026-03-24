import XCTest
@testable import ShortcutLauncher

@MainActor
final class QuickActionsViewModelTests: XCTestCase {
    func test_initial_selection_defaults_to_first_action() {
        let viewModel = QuickActionsViewModel(actions: QuickActionItem.defaultItems())

        XCTAssertEqual(viewModel.selectedID, QuickActionID.openSearch.rawValue)
    }

    func test_move_selection_down_advances_until_last_action() {
        let viewModel = QuickActionsViewModel(actions: QuickActionItem.defaultItems())

        viewModel.moveSelectionDown()
        viewModel.moveSelectionDown()
        viewModel.moveSelectionDown()
        viewModel.moveSelectionDown()
        viewModel.moveSelectionDown()

        XCTAssertEqual(viewModel.selectedID, QuickActionID.quit.rawValue)
    }

    func test_move_selection_up_clamps_at_first_action() {
        let viewModel = QuickActionsViewModel(actions: QuickActionItem.defaultItems())

        viewModel.moveSelectionUp()

        XCTAssertEqual(viewModel.selectedID, QuickActionID.openSearch.rawValue)
    }

    func test_handle_return_executes_selected_action() {
        let expectation = XCTestExpectation(description: "selected action executed")
        let actions = QuickActionItem.defaultItems().map { item in
            guard item.id == .openSettingsFile else {
                return item
            }

            return QuickActionItem(id: item.id, title: item.title) {
                expectation.fulfill()
            }
        }
        let viewModel = QuickActionsViewModel(actions: actions)

        viewModel.moveSelectionDown()
        viewModel.moveSelectionDown()
        viewModel.handleReturn()

        wait(for: [expectation], timeout: 1.0)
    }

    func test_handle_escape_invokes_dismiss_handler() {
        let expectation = XCTestExpectation(description: "dismiss called")
        let viewModel = QuickActionsViewModel(
            actions: QuickActionItem.defaultItems(),
            onDismiss: {
                expectation.fulfill()
            }
        )

        viewModel.handleEscape()

        wait(for: [expectation], timeout: 1.0)
    }
}
