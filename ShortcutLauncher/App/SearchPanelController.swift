import AppKit
import SwiftUI

@MainActor
final class SearchPanelController: NSObject, NSWindowDelegate {
    private let viewModel: SearchViewModel
    private var hostingController: NSHostingController<SearchView>?
    private lazy var panel: NSPanel = makePanel()
    private weak var previousFrontmostApp: NSRunningApplication?
    private var currentPanelHeight = SearchViewPresentation.compactPanelHeight

    init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
        super.init()
    }

    @discardableResult
    func toggle() -> Bool {
        if panel.isVisible {
            hide()
        } else {
            show()
        }

        return panel.isVisible
    }

    func show() {
        capturePreviousFrontmostApp()
        viewModel.resetForDismiss()
        currentPanelHeight = SearchViewPresentation.compactPanelHeight
        updatePanelFrame()
        ensureContent()

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        guard panel.isVisible else {
            viewModel.resetForDismiss()
            currentPanelHeight = SearchViewPresentation.compactPanelHeight
            return
        }

        panel.orderOut(nil)
        viewModel.resetForDismiss()
        currentPanelHeight = SearchViewPresentation.compactPanelHeight
        restorePreviousFrontmostApp()
    }

    func handleEscape() {
        hide()
    }

    func capturePreviousFrontmostApp() {
        let currentApp = NSRunningApplication.current
        previousFrontmostApp = NSWorkspace.shared.frontmostApplication
            .flatMap { app in
                app.processIdentifier == currentApp.processIdentifier ? nil : app
            }
    }

    func restorePreviousFrontmostApp() {
        previousFrontmostApp?.activate(options: [])
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    private func ensureContent() {
        let rootView = SearchView(
            viewModel: viewModel,
            dismiss: { [weak self] in
                self?.handleEscape()
            },
            requestPanelHeightUpdate: { [weak self] height in
                self?.updatePanelHeight(height)
            }
        )

        if let hostingController {
            hostingController.rootView = rootView
        } else {
            let hostingController = NSHostingController(rootView: rootView)
            panel.contentViewController = hostingController
            self.hostingController = hostingController
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: SearchViewPresentation.panelWidth,
                height: SearchViewPresentation.compactPanelHeight
            ),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.delegate = self

        return panel
    }

    private func updatePanelFrame() {
        let fallbackScreen = NSScreen.main ?? NSScreen.screens.first
        let targetScreen = screenContainingMouseLocation() ?? fallbackScreen

        guard let targetScreen else {
            return
        }

        let width = SearchViewPresentation.panelWidth
        let height = currentPanelHeight
        let visibleFrame = targetScreen.visibleFrame
        let clampedHeight = min(height, visibleFrame.height - 40)
        let frame = NSRect(
            x: visibleFrame.midX - (width / 2),
            y: visibleFrame.midY - (clampedHeight / 2),
            width: width,
            height: clampedHeight
        )
        panel.setFrame(frame, display: false)
    }

    private func screenContainingMouseLocation() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
    }

    private func updatePanelHeight(_ height: CGFloat) {
        let nextHeight = max(height, SearchViewPresentation.compactPanelHeight)
        guard abs(nextHeight - currentPanelHeight) > 0.5 else {
            return
        }

        currentPanelHeight = nextHeight

        guard panel.isVisible else {
            return
        }

        updatePanelFrame()
    }

    var panelHeightForTesting: CGFloat {
        currentPanelHeight
    }

    func updatePanelHeightForTesting(_ height: CGFloat) {
        updatePanelHeight(height)
    }
}
