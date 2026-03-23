import AppKit
import XCTest
@testable import ShortcutLauncher

@MainActor
final class SearchPanelSurfaceStyleTests: XCTestCase {
    func test_panel_content_surface_clips_with_matching_corner_radius() {
        let controller = SearchPanelController(
            viewModel: SearchViewModel(index: SearchIndex(documents: []))
        )
        let panel = controller.panelForTesting

        XCTAssertEqual(panel.backgroundColor, .clear)
        XCTAssertFalse(panel.isOpaque)

        guard let contentView = panel.contentView else {
            XCTFail("Expected panel content view")
            return
        }

        XCTAssertTrue(contentView.wantsLayer)
        XCTAssertEqual(contentView.layer?.cornerRadius ?? 0, SearchViewPresentation.panelCornerRadius, accuracy: 0.5)
        XCTAssertEqual(contentView.layer?.cornerCurve, .continuous)
        XCTAssertEqual(contentView.layer?.masksToBounds, true)
    }

    func test_hosting_view_is_transparent_when_panel_is_shown() {
        let controller = SearchPanelController(
            viewModel: SearchViewModel(index: SearchIndex(documents: []))
        )
        _ = controller.toggle()
        defer { _ = controller.toggle() }

        guard let hostingView = controller.panelForTesting.contentViewController?.view else {
            XCTFail("Expected hosting view")
            return
        }

        XCTAssertTrue(hostingView.wantsLayer)
        guard let backgroundColor = hostingView.layer?.backgroundColor,
              let nsColor = NSColor(cgColor: backgroundColor) else {
            XCTFail("Expected hosting view transparent background color")
            return
        }
        XCTAssertEqual(nsColor.alphaComponent, 0, accuracy: 0.01)
    }
}
