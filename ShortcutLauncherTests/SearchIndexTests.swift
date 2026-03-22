import XCTest
@testable import ShortcutLauncher

final class SearchIndexTests: XCTestCase {
    func test_fixture_query_safari_close_tab_prefers_safari() {
        let index = SearchFixtures.makeIndex()
        XCTAssertEqual(index.search("safari close tab").first?.id, "safari.close.tab")
    }

    func test_fixture_query_copy_prefers_exact_action_match() {
        let index = SearchFixtures.makeIndex()
        XCTAssertEqual(index.search("copy").first?.id, "finder.copy")
    }

    func test_fixture_query_jie_tu_prefers_screenshot_record() {
        let index = SearchFixtures.makeIndex()
        XCTAssertEqual(index.search("jie tu").first?.id, "macos.screenshot.area")
    }

    func test_fixture_query_screen_capture_prefers_phrase_alias() {
        let index = SearchFixtures.makeIndex()
        XCTAssertEqual(index.search("screen capture").first?.id, "macos.screenshot.area")
    }

    func test_fixture_query_shortcut_chord_matches_copy() {
        let index = SearchFixtures.makeIndex()
        XCTAssertEqual(index.search("⌘c").first?.id, "finder.copy")
    }

    func test_empty_query_returns_zero_results() {
        let index = SearchFixtures.makeIndex()
        XCTAssertTrue(index.search("").isEmpty)
    }

    func test_result_set_is_capped_at_twenty() {
        let index = SearchFixtures.makeLargeIndex()
        XCTAssertEqual(index.search("copy").count, 20)
    }
}
