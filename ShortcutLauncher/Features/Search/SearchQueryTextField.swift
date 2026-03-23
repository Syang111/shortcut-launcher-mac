import AppKit
import SwiftUI

enum SearchTextFieldCommand: Equatable {
    case moveUp
    case moveDown
    case submit
    case cancel

    init?(selector: Selector) {
        switch selector {
        case #selector(NSResponder.moveUp(_:)):
            self = .moveUp
        case #selector(NSResponder.moveDown(_:)):
            self = .moveDown
        case #selector(NSResponder.insertNewline(_:)):
            self = .submit
        case #selector(NSResponder.cancelOperation(_:)):
            self = .cancel
        default:
            return nil
        }
    }
}

struct SearchQueryTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let fontSize: CGFloat
    let onCommand: (SearchTextFieldCommand) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> SearchQueryNSTextField {
        let textField = SearchQueryNSTextField()
        textField.delegate = context.coordinator
        textField.commandHandler = context.coordinator
        textField.placeholderString = placeholder
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.font = .systemFont(ofSize: fontSize, weight: .medium)
        textField.textColor = .labelColor
        textField.lineBreakMode = .byTruncatingTail
        textField.maximumNumberOfLines = 1
        textField.usesSingleLineMode = true
        textField.cell?.usesSingleLineMode = true
        return textField
    }

    func updateNSView(_ nsView: SearchQueryNSTextField, context: Context) {
        context.coordinator.parent = self

        if nsView.stringValue != text {
            nsView.stringValue = text
        }

        nsView.placeholderString = placeholder
        nsView.font = .systemFont(ofSize: fontSize, weight: .medium)

        if !context.coordinator.didFocus, nsView.window != nil {
            context.coordinator.didFocus = true
            DispatchQueue.main.async { [weak nsView] in
                guard let nsView else {
                    return
                }

                nsView.window?.makeFirstResponder(nsView)
            }
        }
    }

    static func dismantleNSView(_ nsView: SearchQueryNSTextField, coordinator: Coordinator) {
        coordinator.didFocus = false
    }

    final class Coordinator: NSObject, NSTextFieldDelegate, SearchTextFieldCommandHandling {
        var parent: SearchQueryTextField
        var didFocus = false

        init(parent: SearchQueryTextField) {
            self.parent = parent
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let textField = notification.object as? NSTextField else {
                return
            }

            let nextValue = textField.stringValue
            if parent.text != nextValue {
                parent.text = nextValue
            }
        }

        func handle(_ command: SearchTextFieldCommand) {
            parent.onCommand(command)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            guard let command = SearchTextFieldCommand(selector: commandSelector) else {
                return false
            }

            handle(command)
            return true
        }
    }
}

protocol SearchTextFieldCommandHandling: AnyObject {
    func handle(_ command: SearchTextFieldCommand)
}

final class SearchQueryNSTextField: NSTextField {
    weak var commandHandler: SearchTextFieldCommandHandling?

    override func doCommand(by selector: Selector) {
        if let command = SearchTextFieldCommand(selector: selector) {
            commandHandler?.handle(command)
            return
        }

        super.doCommand(by: selector)
    }
}
