import AppKit
import SwiftUI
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

    func test_zero_result_query_clears_selection() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        XCTAssertNotNil(viewModel.selectedID)

        viewModel.updateQuery("zzz")

        XCTAssertTrue(viewModel.results.isEmpty)
        XCTAssertNil(viewModel.selectedID)
    }

    func test_query_change_with_results_resets_selection_to_first_visible_result() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        viewModel.moveSelectionDown()
        XCTAssertNotEqual(viewModel.selectedID, viewModel.results.first?.id)

        viewModel.updateQuery("close")

        XCTAssertFalse(viewModel.results.isEmpty)
        XCTAssertEqual(viewModel.selectedID, viewModel.results.first?.id)
    }

    func test_move_selection_traverses_intermediate_rows() {
        let viewModel = SearchViewModel(index: .largeFixture)

        viewModel.updateQuery("copy")

        let resultIDs = viewModel.results.map(\.id)
        XCTAssertGreaterThanOrEqual(resultIDs.count, 3)
        XCTAssertEqual(viewModel.selectedID, resultIDs[0])

        viewModel.moveSelectionDown()
        XCTAssertEqual(viewModel.selectedID, resultIDs[1])

        viewModel.moveSelectionDown()
        XCTAssertEqual(viewModel.selectedID, resultIDs[2])

        viewModel.moveSelectionUp()
        XCTAssertEqual(viewModel.selectedID, resultIDs[1])
    }

    func test_selection_clamps_and_does_not_wrap() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("copy")
        viewModel.moveSelectionUp()

        XCTAssertEqual(viewModel.selectedID, "finder.copy")
    }

    func test_selection_clamps_at_last_row_without_wrapping() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("close")
        let resultIDs = viewModel.results.map(\.id)
        XCTAssertGreaterThanOrEqual(resultIDs.count, 2)

        for _ in 0..<resultIDs.count + 2 {
            viewModel.moveSelectionDown()
        }

        XCTAssertEqual(viewModel.selectedID, resultIDs.last)
    }

    func test_move_commands_are_no_ops_for_single_result_query() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("selected area")

        XCTAssertEqual(viewModel.results.map(\.id), ["macos.screenshot.area"])
        XCTAssertEqual(viewModel.selectedID, "macos.screenshot.area")

        viewModel.moveSelectionDown()
        XCTAssertEqual(viewModel.selectedID, "macos.screenshot.area")

        viewModel.moveSelectionUp()
        XCTAssertEqual(viewModel.selectedID, "macos.screenshot.area")
    }

    func test_multi_result_query_that_becomes_single_result_selects_sole_visible_result() {
        let viewModel = SearchViewModel(index: .fixture)

        viewModel.updateQuery("screen")
        XCTAssertGreaterThan(viewModel.results.count, 1)

        viewModel.moveSelectionDown()
        XCTAssertEqual(viewModel.selectedID, viewModel.results[1].id)

        viewModel.updateQuery("selected area")

        XCTAssertEqual(viewModel.results.map(\.id), ["macos.screenshot.area"])
        XCTAssertEqual(viewModel.selectedID, "macos.screenshot.area")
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

    func test_removing_seeded_shortcut_from_user_file_removes_it_from_search() async throws {
        let coordinator = try await ReloadCoordinatorHarness.seededOnlyFixture()

        try await coordinator.replaceUserFile(with: "[]")
        let results = try await coordinator.currentResults("copy")

        XCTAssertFalse(results.contains(where: { $0.action == "Copy" }))
    }

    func test_delete_user_file_recreates_seeded_records() async throws {
        let coordinator = try await ReloadCoordinatorHarness.fixture()

        try await coordinator.deleteUserFile()
        let results = try await coordinator.currentResults("copy")

        XCTAssertTrue(results.contains(where: { $0.action == "Copy" }))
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

final class SearchViewPresentationTests: XCTestCase {
    func test_selected_row_presentation_tracks_selected_id_changes() {
        let first = SearchFixtures.records()[0]
        let second = SearchFixtures.records()[1]

        XCTAssertTrue(SearchViewPresentation.isSelected(recordID: first.id, selectedID: first.id))
        XCTAssertFalse(SearchViewPresentation.isSelected(recordID: second.id, selectedID: first.id))
        XCTAssertTrue(SearchViewPresentation.isSelected(recordID: second.id, selectedID: second.id))
    }

    func test_single_selected_result_minimum_height_fits_selected_row_layout() {
        let minimumHeight = SearchViewPresentation.minimumVisibleListHeight(
            resultCount: 1,
            hasSelectedVisibleRow: true
        )

        XCTAssertEqual(minimumHeight, 94)
    }

    func test_empty_query_uses_compact_panel_height() {
        XCTAssertEqual(SearchViewPresentation.compactPanelHeight, 92)
        XCTAssertEqual(
            SearchViewPresentation.panelHeight(
                queryIsEmpty: true,
                resultCount: 0,
                hasSelectedVisibleRow: false
            ),
            92
        )
    }

    func test_multiple_results_list_height_accounts_for_one_selected_row() {
        let minimumHeight = SearchViewPresentation.minimumVisibleListHeight(
            resultCount: 3,
            hasSelectedVisibleRow: true
        )

        XCTAssertEqual(minimumHeight, 210)
    }

    func test_multiple_results_without_selected_row_use_unselected_heights_only() {
        let minimumHeight = SearchViewPresentation.minimumVisibleListHeight(
            resultCount: 3,
            hasSelectedVisibleRow: false
        )

        XCTAssertEqual(minimumHeight, 194)
    }

    func test_list_height_caps_at_maximum_visible_results() {
        let minimumHeight = SearchViewPresentation.minimumVisibleListHeight(
            resultCount: 20,
            hasSelectedVisibleRow: true
        )

        XCTAssertEqual(minimumHeight, 384)
    }

    func test_expanded_panel_height_wraps_header_and_single_result_viewport() {
        let panelHeight = SearchViewPresentation.panelHeight(
            queryIsEmpty: false,
            resultCount: 1,
            hasSelectedVisibleRow: true
        )

        XCTAssertEqual(panelHeight, 183)
    }

    func test_non_empty_query_without_results_uses_empty_results_height_contract() {
        let panelHeight = SearchViewPresentation.panelHeight(
            queryIsEmpty: false,
            resultCount: 0,
            hasSelectedVisibleRow: false
        )

        XCTAssertEqual(panelHeight, 221)
    }

    func test_panel_height_shrinks_when_result_count_drops() {
        let tallPanelHeight = SearchViewPresentation.panelHeight(
            queryIsEmpty: false,
            resultCount: 6,
            hasSelectedVisibleRow: true
        )
        let shortPanelHeight = SearchViewPresentation.panelHeight(
            queryIsEmpty: false,
            resultCount: 1,
            hasSelectedVisibleRow: true
        )

        XCTAssertGreaterThan(tallPanelHeight, shortPanelHeight)
        XCTAssertEqual(tallPanelHeight, 473)
        XCTAssertEqual(shortPanelHeight, 183)
    }

    func test_search_field_font_stays_at_least_eight_points_larger_than_action_font() {
        XCTAssertGreaterThanOrEqual(
            SearchViewPresentation.searchFieldFontSize - SearchViewPresentation.actionFontSize,
            8
        )
    }

    func test_panel_size_matches_compact_spotlight_contract() {
        XCTAssertEqual(SearchViewPresentation.panelWidth, 720)
        XCTAssertEqual(SearchViewPresentation.maximumVisibleResults, 6)
    }
}

final class SearchResultRowViewTests: XCTestCase {
    func test_metadata_line_includes_app_and_textual_shortcut() {
        let record = SearchFixtures.records().first { $0.id == "macos.screenshot.area" }!

        XCTAssertEqual(
            SearchResultRowView.metadataLine(for: record),
            "macOS  shift+command+4"
        )
    }
}

@MainActor
final class SearchTextFieldCommandTests: XCTestCase {
    func test_supported_selectors_map_to_search_commands() {
        XCTAssertEqual(
            SearchTextFieldCommand(selector: #selector(NSResponder.moveUp(_:))),
            .moveUp
        )
        XCTAssertEqual(
            SearchTextFieldCommand(selector: #selector(NSResponder.moveDown(_:))),
            .moveDown
        )
        XCTAssertEqual(
            SearchTextFieldCommand(selector: #selector(NSResponder.insertNewline(_:))),
            .submit
        )
        XCTAssertEqual(
            SearchTextFieldCommand(selector: #selector(NSResponder.cancelOperation(_:))),
            .cancel
        )
    }

    func test_unsupported_selectors_do_not_map_to_search_commands() {
        XCTAssertNil(SearchTextFieldCommand(selector: #selector(NSResponder.insertTab(_:))))
    }

    func test_cursor_movement_selectors_do_not_map_to_search_commands() {
        XCTAssertNil(SearchTextFieldCommand(selector: #selector(NSResponder.moveLeft(_:))))
        XCTAssertNil(SearchTextFieldCommand(selector: #selector(NSResponder.moveRight(_:))))
    }

    func test_field_editor_routes_vertical_navigation_commands_to_search_actions() {
        let recorder = SearchTextFieldCommandRecorder()
        let coordinator = makeCoordinator(recorder: recorder)
        let delegate = coordinator as NSControlTextEditingDelegate

        let didHandleDown = delegate.control?(
            NSTextField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.moveDown(_:))
        )
        let didHandleUp = delegate.control?(
            NSTextField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.moveUp(_:))
        )

        XCTAssertEqual(didHandleDown, true)
        XCTAssertEqual(didHandleUp, true)
        XCTAssertEqual(recorder.commands, [.moveDown, .moveUp])
    }

    func test_field_editor_leaves_horizontal_cursor_commands_with_text_system() {
        let recorder = SearchTextFieldCommandRecorder()
        let coordinator = makeCoordinator(recorder: recorder)
        let delegate = coordinator as NSControlTextEditingDelegate

        let didHandleLeft = delegate.control?(
            NSTextField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.moveLeft(_:))
        )
        let didHandleRight = delegate.control?(
            NSTextField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.moveRight(_:))
        )

        XCTAssertEqual(didHandleLeft, false)
        XCTAssertEqual(didHandleRight, false)
        XCTAssertTrue(recorder.commands.isEmpty)
    }

    func test_field_editor_keeps_submit_and_cancel_commands_mapped() {
        let recorder = SearchTextFieldCommandRecorder()
        let coordinator = makeCoordinator(recorder: recorder)
        let delegate = coordinator as NSControlTextEditingDelegate

        let didHandleSubmit = delegate.control?(
            NSTextField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.insertNewline(_:))
        )
        let didHandleCancel = delegate.control?(
            NSTextField(),
            textView: NSTextView(),
            doCommandBy: #selector(NSResponder.cancelOperation(_:))
        )

        XCTAssertEqual(didHandleSubmit, true)
        XCTAssertEqual(didHandleCancel, true)
        XCTAssertEqual(recorder.commands, [.submit, .cancel])
    }

    private func makeCoordinator(
        recorder: SearchTextFieldCommandRecorder
    ) -> SearchQueryTextField.Coordinator {
        var text = ""
        let field = SearchQueryTextField(
            text: Binding(
                get: { text },
                set: { text = $0 }
            ),
            placeholder: "Search shortcuts",
            fontSize: SearchViewPresentation.searchFieldFontSize,
            onCommand: { recorder.commands.append($0) }
        )

        return field.makeCoordinator()
    }
}

private final class SearchTextFieldCommandRecorder {
    var commands: [SearchTextFieldCommand] = []
}

@MainActor
final class SearchPanelControllerTests: XCTestCase {
    func test_panel_uses_borderless_key_capable_surface_without_titlebar_chrome() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))
        let panel = controller.panelForTesting

        XCTAssertTrue(panel.styleMask.contains(.borderless))
        XCTAssertFalse(panel.styleMask.contains(.titled))
        XCTAssertFalse(panel.styleMask.contains(.fullSizeContentView))
        XCTAssertTrue(panel.canBecomeKey)
        XCTAssertTrue(panel.canBecomeMain)
        XCTAssertFalse(panel.hasShadow)
        XCTAssertEqual(panel.backgroundColor, .clear)
        XCTAssertFalse(panel.isOpaque)
    }

    func test_toggle_shows_and_hides_panel() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))

        XCTAssertTrue(controller.toggle())
        XCTAssertTrue(controller.panelForTesting.isVisible)

        XCTAssertFalse(controller.toggle())
        XCTAssertFalse(controller.panelForTesting.isVisible)
    }

    func test_show_prepares_search_field_as_initial_first_responder() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))

        controller.show()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))

        XCTAssertTrue(controller.panelForTesting.isVisible)
        XCTAssertNotNil(controller.panelForTesting.initialFirstResponder)
    }

    func test_handle_escape_hides_visible_panel() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))

        XCTAssertTrue(controller.toggle())
        XCTAssertTrue(controller.panelForTesting.isVisible)

        controller.handleEscape()

        XCTAssertFalse(controller.panelForTesting.isVisible)
    }

    func test_hide_resets_cached_panel_height_to_compact_shell_even_when_not_visible() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))

        controller.updatePanelHeightForTesting(473)
        XCTAssertEqual(controller.panelHeightForTesting, 473)

        controller.hide()

        XCTAssertEqual(controller.panelHeightForTesting, SearchViewPresentation.compactPanelHeight)
    }

    func test_visible_panel_preserves_user_dragged_position_when_height_changes() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))
        let visibleFrame = NSRect(x: 100, y: 0, width: 1440, height: 1000)
        let initialFrame = controller.panelFrameForTesting(
            visibleFrame: visibleFrame,
            currentFrame: .zero,
            height: SearchViewPresentation.compactPanelHeight,
            didUserMove: false
        )
        let movedFrame = NSRect(
            x: initialFrame.origin.x + 84,
            y: initialFrame.origin.y - 36,
            width: initialFrame.width,
            height: initialFrame.height
        )
        let updatedFrame = controller.panelFrameForTesting(
            visibleFrame: visibleFrame,
            currentFrame: movedFrame,
            height: 473,
            didUserMove: true
        )

        XCTAssertEqual(updatedFrame.minX, movedFrame.minX, accuracy: 0.5)
        XCTAssertEqual(updatedFrame.maxY, movedFrame.maxY, accuracy: 0.5)
        XCTAssertEqual(updatedFrame.height, 473, accuracy: 0.5)
    }

    func test_reopening_panel_recenters_after_previous_session_drag() {
        let controller = SearchPanelController(viewModel: SearchViewModel(index: .fixture))
        let visibleFrame = NSRect(x: 100, y: 0, width: 1440, height: 1000)
        let centeredFrame = controller.panelFrameForTesting(
            visibleFrame: visibleFrame,
            currentFrame: .zero,
            height: SearchViewPresentation.compactPanelHeight,
            didUserMove: false
        )
        let movedFrame = NSRect(
            x: centeredFrame.origin.x + 72,
            y: centeredFrame.origin.y - 28,
            width: centeredFrame.width,
            height: centeredFrame.height
        )
        let reopenedFrame = controller.panelFrameForTesting(
            visibleFrame: visibleFrame,
            currentFrame: movedFrame,
            height: SearchViewPresentation.compactPanelHeight,
            didUserMove: false
        )

        XCTAssertEqual(reopenedFrame.minX, centeredFrame.minX, accuracy: 0.5)
        XCTAssertEqual(reopenedFrame.minY, centeredFrame.minY, accuracy: 0.5)
    }
}

private extension SearchIndex {
    static var fixture: SearchIndex {
        SearchFixtures.makeIndex()
    }

    static var largeFixture: SearchIndex {
        SearchFixtures.makeLargeIndex()
    }

    static var fixtureWithoutFinderCopy: SearchIndex {
        try! SearchIndex(records: SearchFixtures.records().filter { $0.id != "finder.copy" })
    }
}

private actor ReloadCoordinatorHarness {
    private let rootURL: URL
    private let fileManager: ReloadHarnessFileManager
    private let loader: ReloadHarnessResourceLoader
    private let coordinator: ReloadCoordinator
    private let userURL: URL

    static func fixture() async throws -> ReloadCoordinatorHarness {
        try await ReloadCoordinatorHarness(
            builtin: reloadBuiltinJSON,
            user: reloadUserJSON
        )
    }

    static func seededOnlyFixture() async throws -> ReloadCoordinatorHarness {
        try await ReloadCoordinatorHarness(
            builtin: reloadBuiltinJSON,
            user: nil
        )
    }

    init(builtin: String, user: String?) async throws {
        let bundleIdentifier = "com.shiyang.shortcut-launcher"
        let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let fileManager = ReloadHarnessFileManager(applicationSupportRoot: rootURL)
        let userURL = rootURL
            .appendingPathComponent("shortcut-launcher", isDirectory: true)
            .appendingPathComponent("shortcuts.user.json", isDirectory: false)
        let loader = ReloadHarnessResourceLoader(
            builtin: builtin,
            userURL: userURL,
            fileManager: fileManager
        )
        let diagnosticsStore = await MainActor.run { DiagnosticsStore() }
        let repository = await MainActor.run {
            ShortcutRepository(
                resourceLoader: loader,
                diagnosticsStore: diagnosticsStore,
                fileManager: fileManager,
                bundleIdentifier: bundleIdentifier
            )
        }
        let viewModel = await MainActor.run {
            SearchViewModel(index: SearchIndex(documents: []))
        }

        if let user {
            try fileManager.createDirectory(at: userURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(user.utf8).write(to: userURL)
        }

        self.rootURL = rootURL
        self.fileManager = fileManager
        self.loader = loader
        self.coordinator = ReloadCoordinator(repository: repository, viewModel: viewModel)
        self.userURL = userURL

        try await coordinator.loadInitialIndex()
    }

    func currentResults(_ query: String) async throws -> [ShortcutRecord] {
        await coordinator.currentResults(for: query)
    }

    func applyInvalidUserJSON() async throws {
        try await replaceUserFile(with: reloadInvalidJSON)
    }

    func replaceUserFile(with raw: String) async throws {
        try fileManager.createDirectory(at: userURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(raw.utf8).write(to: userURL, options: .atomic)
        try await coordinator.reloadKeepingLastValid()
    }

    func deleteUserFile() async throws {
        if fileManager.fileExists(atPath: userURL.path) {
            try fileManager.removeItem(at: userURL)
        }
        try await coordinator.reloadKeepingLastValid()
    }

    deinit {
        try? FileManager.default.removeItem(at: rootURL)
    }
}

private final class ReloadHarnessResourceLoader: ShortcutResourceLoading {
    private let builtinPayload: Data
    private let userURL: URL
    private let fileManager: FileManager

    init(builtin: String, userURL: URL, fileManager: FileManager) {
        builtinPayload = Data(builtin.utf8)
        self.userURL = userURL
        self.fileManager = fileManager
    }

    func builtinData() throws -> Data {
        builtinPayload
    }

    func userOverrideData() throws -> Data? {
        guard fileManager.fileExists(atPath: userURL.path) else {
            return nil
        }
        return try Data(contentsOf: userURL)
    }
}

private final class ReloadHarnessFileManager: FileManager {
    private let applicationSupportRoot: URL

    init(applicationSupportRoot: URL) {
        self.applicationSupportRoot = applicationSupportRoot
        super.init()
    }

    override func urls(for directory: SearchPathDirectory, in domainMask: SearchPathDomainMask) -> [URL] {
        if directory == .applicationSupportDirectory, domainMask == .userDomainMask {
            return [applicationSupportRoot]
        }

        return super.urls(for: directory, in: domainMask)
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
