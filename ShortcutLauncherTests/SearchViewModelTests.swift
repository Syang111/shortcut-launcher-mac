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
        viewModel.applyReload(newIndex: .fixtureWithoutFinderCopy)

        XCTAssertEqual(viewModel.selectedID, "notes.copy.link")
    }

    func test_reload_preserves_query_and_selected_id_when_still_present() async {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        let selected = viewModel.selectedID
        viewModel.applyReload(newIndex: .fixture)

        XCTAssertEqual(viewModel.query, "copy")
        XCTAssertEqual(viewModel.selectedID, selected)
    }

    func test_reload_with_invalid_json_keeps_previous_results() async throws {
        let coordinator = try await ReloadCoordinatorHarness.fixture()

        let before = try await coordinator.currentResults("copy")
        try await coordinator.applyInvalidUserJSON()
        let after = try await coordinator.currentResults("copy")

        XCTAssertEqual(after, before)
    }

    func test_delete_user_file_reverts_to_builtin_records() async throws {
        let coordinator = try await ReloadCoordinatorHarness.fixture()

        try await coordinator.deleteUserFile()
        let results = try await coordinator.currentResults("copy")

        XCTAssertTrue(results.contains(where: { $0.id == "finder.copy" }))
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

private actor ReloadCoordinatorHarness {
    private let loader: ReloadHarnessResourceLoader
    private let coordinator: ReloadCoordinator

    static func fixture() async throws -> ReloadCoordinatorHarness {
        try await ReloadCoordinatorHarness(
            builtin: reloadBuiltinJSON,
            user: reloadUserJSON
        )
    }

    init(builtin: String, user: String?) async throws {
        let loader = ReloadHarnessResourceLoader(builtin: builtin, user: user)
        let diagnosticsStore = await MainActor.run { DiagnosticsStore() }
        let repository = await MainActor.run {
            ShortcutRepository(resourceLoader: loader, diagnosticsStore: diagnosticsStore)
        }
        let viewModel = await MainActor.run {
            SearchViewModel(index: SearchIndex(documents: []))
        }

        self.loader = loader
        self.coordinator = ReloadCoordinator(repository: repository, viewModel: viewModel)

        try await coordinator.loadInitialIndex()
    }

    func currentResults(_ query: String) async throws -> [ShortcutRecord] {
        await coordinator.currentResults(for: query)
    }

    func applyInvalidUserJSON() async throws {
        loader.swapUserData(reloadInvalidJSON)
        try await coordinator.reloadKeepingLastValid()
    }

    func deleteUserFile() async throws {
        loader.swapUserData(nil)
        try await coordinator.reloadKeepingLastValid()
    }
}

private final class ReloadHarnessResourceLoader: ShortcutResourceLoading {
    private var builtinPayload: Data
    private var userPayload: Data?

    init(builtin: String, user: String?) {
        builtinPayload = Data(builtin.utf8)
        userPayload = user.map { Data($0.utf8) }
    }

    func builtinData() throws -> Data {
        builtinPayload
    }

    func userOverrideData() throws -> Data? {
        userPayload
    }

    func swapUserData(_ raw: String?) {
        userPayload = raw.map { Data($0.utf8) }
    }
}

private let reloadBuiltinJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C",
    "tokens": ["copy item", "cmd c"]
  }
]
"""

private let reloadUserJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+Shift+C",
    "tokens": ["copy item", "cmd shift c"]
  }
]
"""

private let reloadInvalidJSON = """
[
  {
    "id": "finder.copy",
"""
