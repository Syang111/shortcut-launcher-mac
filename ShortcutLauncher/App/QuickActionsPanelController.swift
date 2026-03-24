import AppKit
import Carbon
import SwiftUI

private final class QuickActionsPanel: NSPanel {
    var handleKeyEvent: ((NSEvent) -> Bool)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard handleKeyEvent?(event) != true else {
            return
        }

        super.keyDown(with: event)
    }
}

@MainActor
protocol QuickActionsPanelControlling: AnyObject {
    @discardableResult
    func toggle() -> Bool
}

@MainActor
final class QuickActionsPanelController: NSObject, NSWindowDelegate, QuickActionsPanelControlling {
    private let viewModel: QuickActionsViewModel
    private var hostingController: NSHostingController<QuickActionsView>?
    private lazy var panel: QuickActionsPanel = makePanel()

    init(viewModel: QuickActionsViewModel) {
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
        ensureContent()
        centerPanel()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeMain()
        if let contentView = panel.contentView {
            panel.makeFirstResponder(contentView)
        }
    }

    func hide() {
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    private func ensureContent() {
        let rootView = QuickActionsView(viewModel: viewModel)

        if let hostingController {
            hostingController.rootView = rootView
        } else {
            let hostingController = NSHostingController(rootView: rootView)
            panel.contentViewController = hostingController
            self.hostingController = hostingController
        }
    }

    private func makePanel() -> QuickActionsPanel {
        let panel = QuickActionsPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 280),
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
        panel.hasShadow = true
        panel.delegate = self
        panel.handleKeyEvent = { [weak self] event in
            self?.handleKeyEvent(event) ?? false
        }

        return panel
    }

    private func centerPanel() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else {
            return
        }

        let visibleFrame = screen.visibleFrame
        let frame = NSRect(
            x: visibleFrame.midX - (panel.frame.width / 2),
            y: visibleFrame.midY - (panel.frame.height / 2),
            width: panel.frame.width,
            height: panel.frame.height
        )
        panel.setFrame(frame, display: false)
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        switch event.keyCode {
        case UInt16(kVK_DownArrow):
            viewModel.moveSelectionDown()
            return true
        case UInt16(kVK_UpArrow):
            viewModel.moveSelectionUp()
            return true
        case UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter):
            viewModel.handleReturn()
            return true
        case UInt16(kVK_Escape):
            hide()
            return true
        default:
            return false
        }
    }

    var panelForTesting: NSPanel {
        panel
    }

    var selectedIDForTesting: String? {
        viewModel.selectedID
    }

    @discardableResult
    func handleKeyDownForTesting(keyCode: UInt16) -> Bool {
        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: panel.windowNumber,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: keyCode
        )

        guard let event else {
            return false
        }

        return handleKeyEvent(event)
    }
}
