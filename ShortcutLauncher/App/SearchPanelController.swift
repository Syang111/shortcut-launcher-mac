import AppKit
import SwiftUI

@MainActor
protocol SearchPanelControlling: AnyObject {
    @discardableResult
    func toggle() -> Bool
}

private final class SpotlightPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class SearchPanelController: NSObject, NSWindowDelegate, SearchPanelControlling {
    private let viewModel: SearchViewModel
    private let diagnosticsStore: DiagnosticsStore?
    private var hostingController: NSHostingController<SearchView>?
    private lazy var panel: NSPanel = makePanel()
    private weak var previousFrontmostApp: NSRunningApplication?
    private var currentPanelHeight = SearchViewPresentation.compactPanelHeight
    private var didUserMovePanelThisSession = false
    private var isUpdatingPanelFrame = false

    init(viewModel: SearchViewModel, diagnosticsStore: DiagnosticsStore? = nil) {
        self.viewModel = viewModel
        self.diagnosticsStore = diagnosticsStore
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
        recordDiagnostic("search panel show requested")
        capturePreviousFrontmostApp()
        viewModel.resetForDismiss()
        currentPanelHeight = SearchViewPresentation.compactPanelHeight
        didUserMovePanelThisSession = false
        updatePanelFrame()
        ensureContent()

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeMain()
        focusSearchField()
        recordDiagnostic("search panel became visible")
    }

    func hide() {
        guard panel.isVisible else {
            viewModel.resetForDismiss()
            currentPanelHeight = SearchViewPresentation.compactPanelHeight
            return
        }

        recordDiagnostic("search panel hide requested")
        panel.orderOut(nil)
        viewModel.resetForDismiss()
        currentPanelHeight = SearchViewPresentation.compactPanelHeight
        didUserMovePanelThisSession = false
        restorePreviousFrontmostApp()
        recordDiagnostic("search panel hidden")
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
        recordDiagnostic("search panel resigned key window")
        hide()
    }

    func windowDidMove(_ notification: Notification) {
        guard panel.isVisible, !isUpdatingPanelFrame else {
            return
        }

        didUserMovePanelThisSession = true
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
            styleHostingView(hostingController.view)
        } else {
            let hostingController = NSHostingController(rootView: rootView)
            styleHostingView(hostingController.view)
            panel.contentViewController = hostingController
            self.hostingController = hostingController
        }
    }

    private func makePanel() -> NSPanel {
        let panel = SpotlightPanel(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: SearchViewPresentation.panelWidth,
                height: SearchViewPresentation.compactPanelHeight
            ),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.delegate = self
        stylePanelContentSurface(panel)

        return panel
    }

    private func updatePanelFrame() {
        let fallbackScreen = NSScreen.main ?? NSScreen.screens.first
        let targetScreen = screenContainingMouseLocation() ?? fallbackScreen

        guard let targetScreen else {
            return
        }

        let visibleFrame = targetScreen.visibleFrame
        let frame = panelFrame(
            visibleFrame: visibleFrame,
            currentFrame: panel.frame,
            height: currentPanelHeight,
            didUserMove: panel.isVisible && didUserMovePanelThisSession
        )

        isUpdatingPanelFrame = true
        panel.setFrame(frame, display: false)
        isUpdatingPanelFrame = false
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

    private func panelFrame(
        visibleFrame: NSRect,
        currentFrame: NSRect,
        height: CGFloat,
        didUserMove: Bool
    ) -> NSRect {
        let width = SearchViewPresentation.panelWidth
        let clampedHeight = min(height, visibleFrame.height - 40)

        guard didUserMove else {
            return NSRect(
                x: visibleFrame.midX - (width / 2),
                y: visibleFrame.midY - (clampedHeight / 2),
                width: width,
                height: clampedHeight
            )
        }

        let preservedTopEdge = currentFrame.maxY
        let maxX = visibleFrame.maxX - width
        let minY = visibleFrame.minY
        let maxY = visibleFrame.maxY

        let x = min(max(currentFrame.minX, visibleFrame.minX), maxX)
        let y = min(max(preservedTopEdge - clampedHeight, minY), maxY - clampedHeight)

        return NSRect(
            x: x,
            y: y,
            width: width,
            height: clampedHeight
        )
    }

    var panelHeightForTesting: CGFloat {
        currentPanelHeight
    }

    var panelForTesting: NSPanel {
        panel
    }

    func updatePanelHeightForTesting(_ height: CGFloat) {
        updatePanelHeight(height)
    }

    func panelFrameForTesting(
        visibleFrame: NSRect,
        currentFrame: NSRect,
        height: CGFloat,
        didUserMove: Bool
    ) -> NSRect {
        panelFrame(
            visibleFrame: visibleFrame,
            currentFrame: currentFrame,
            height: max(height, SearchViewPresentation.compactPanelHeight),
            didUserMove: didUserMove
        )
    }

    private func stylePanelContentSurface(_ panel: NSPanel) {
        guard let contentView = panel.contentView else {
            return
        }

        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = NSColor.clear.cgColor
        contentView.layer?.cornerRadius = SearchViewPresentation.panelCornerRadius
        contentView.layer?.cornerCurve = .continuous
        contentView.layer?.masksToBounds = true
    }

    private func styleHostingView(_ view: NSView) {
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
    }

    private func recordDiagnostic(_ message: String) {
        diagnosticsStore?.record(DiagnosticEntry(level: .info, message: message))
    }

    private func focusSearchField(retriesRemaining: Int = 4) {
        guard panel.isVisible else {
            return
        }

        guard let searchField = findSearchField(in: panel.contentView) else {
            guard retriesRemaining > 0 else {
                return
            }

            DispatchQueue.main.async { [weak self] in
                self?.focusSearchField(retriesRemaining: retriesRemaining - 1)
            }
            return
        }

        panel.initialFirstResponder = searchField
        if panel.firstResponder !== searchField {
            panel.makeFirstResponder(searchField)
        }

        let hasTextFocus = panel.firstResponder === searchField || panel.firstResponder is NSTextView
        guard !hasTextFocus, retriesRemaining > 0 else {
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.focusSearchField(retriesRemaining: retriesRemaining - 1)
        }
    }

    private func findSearchField(in rootView: NSView?) -> SearchQueryNSTextField? {
        guard let rootView else {
            return nil
        }

        if let field = rootView as? SearchQueryNSTextField {
            return field
        }

        for subview in rootView.subviews {
            if let field = findSearchField(in: subview) {
                return field
            }
        }

        return nil
    }
}
