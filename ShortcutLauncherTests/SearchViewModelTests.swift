import XCTest
@testable import ShortcutLauncher

@MainActor
final class SearchViewModelTests: XCTestCase {
    func test_empty_query_has_no_selection() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("")

        XCTAssertNil(viewModel.selectedID)
    }

    func test_arrow_keys_do_nothing_without_results() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("zzz")
        viewModel.moveSelectionDown()

        XCTAssertNil(viewModel.selectedID)
    }

    func test_first_result_is_selected_for_non_empty_query() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")

        XCTAssertEqual(viewModel.selectedID, "finder.copy")
    }

    func test_selection_clamps_and_does_not_wrap() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        viewModel.moveSelectionUp()

        XCTAssertEqual(viewModel.selectedID, "finder.copy")
    }

    func test_return_is_a_no_op() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        let before = viewModel.selectedID
        viewModel.handleReturn()

        XCTAssertEqual(viewModel.selectedID, before)
    }

    func test_reload_falls_back_to_first_result_when_selected_id_disappears() async {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        await viewModel.applyReload(newIndex: .fixtureWithoutFinderCopy)

        XCTAssertEqual(viewModel.selectedID, "notes.copy.link")
    }

    func test_reset_for_dismiss_clears_query_results_and_selection() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        viewModel.resetForDismiss()

        XCTAssertEqual(viewModel.query, "")
        XCTAssertTrue(viewModel.results.isEmpty)
        XCTAssertNil(viewModel.selectedID)
    }
}

private extension SearchIndex {
    static var fixture: SearchIndex {
        SearchFixtures.makeIndex()
    }

    static var fixtureWithoutFinderCopy: SearchIndex {
        try! SearchIndex(records: SearchFixtures.records().filter { $0.id != "finder.copy" })
    }
}
