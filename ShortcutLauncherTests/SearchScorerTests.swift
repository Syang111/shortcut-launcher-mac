import XCTest
@testable import ShortcutLauncher

final class SearchScorerTests: XCTestCase {
    func test_exact_action_match_beats_token_only_match_for_copy() {
        let scorer = SearchScorer()
        let finder = SearchFixtures.makeIndex().documents.first { $0.record.id == "finder.copy" }!
        let tokenOnlyRecord = ShortcutRecord(
            id: "helper.duplicate.selection",
            app: "Helper",
            bundleID: nil,
            action: "Duplicate Selection",
            shortcut: "Command+D",
            tokens: ["copy item"],
            category: nil,
            source: .builtin
        )
        let tokenOnlyDocument = try! IndexedShortcut(record: tokenOnlyRecord)

        let finderScore = scorer.score(query: "copy", document: finder)
        let tokenOnlyScore = scorer.score(query: "copy", document: tokenOnlyDocument)

        XCTAssertGreaterThan(finderScore.coverageCount, 0)
        XCTAssertGreaterThan(tokenOnlyScore.coverageCount, 0)
        XCTAssertGreaterThan(finderScore.totalScore, tokenOnlyScore.totalScore)
        XCTAssertGreaterThan(finderScore.actionSubtotal, tokenOnlyScore.actionSubtotal)
    }

    func test_phrase_alias_boost_beats_related_screen_result() {
        let scorer = SearchScorer()
        let documents = SearchFixtures.makeIndex().documents
        let screenshot = documents.first { $0.record.id == "macos.screenshot.area" }!
        let recording = documents.first { $0.record.id == "screen.studio.start.recording" }!

        let screenshotScore = scorer.score(query: "screen capture", document: screenshot)
        let recordingScore = scorer.score(query: "screen capture", document: recording)

        XCTAssertGreaterThan(screenshotScore.coverageCount, 0)
        XCTAssertGreaterThan(recordingScore.coverageCount, 0)
        XCTAssertGreaterThan(screenshotScore.totalScore, recordingScore.totalScore)
    }
}
