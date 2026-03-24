import Combine

enum QuickActionID: String, CaseIterable {
    case openSearch
    case openUserShortcuts
    case openSettingsFile
    case diagnostics
    case quit
}

struct QuickActionItem: Identifiable {
    let id: QuickActionID
    let title: String
    let perform: @MainActor () -> Void

    init(
        id: QuickActionID,
        title: String,
        perform: @escaping @MainActor () -> Void = {}
    ) {
        self.id = id
        self.title = title
        self.perform = perform
    }

    static func defaultItems() -> [QuickActionItem] {
        [
            QuickActionItem(id: .openSearch, title: "Open Search"),
            QuickActionItem(id: .openUserShortcuts, title: "Open User Shortcuts"),
            QuickActionItem(id: .openSettingsFile, title: "Open Settings File"),
            QuickActionItem(id: .diagnostics, title: "Diagnostics"),
            QuickActionItem(id: .quit, title: "Quit")
        ]
    }
}

@MainActor
final class QuickActionsViewModel: ObservableObject {
    let actions: [QuickActionItem]
    let onDismiss: @MainActor () -> Void

    @Published private(set) var selectedID: String?

    init(
        actions: [QuickActionItem],
        onDismiss: @escaping @MainActor () -> Void = {}
    ) {
        self.actions = actions
        self.onDismiss = onDismiss
        selectedID = actions.first?.id.rawValue
    }

    func moveSelectionDown() {
        moveSelection(by: 1)
    }

    func moveSelectionUp() {
        moveSelection(by: -1)
    }

    func handleReturn() {
        guard let selectedID,
              let action = actions.first(where: { $0.id.rawValue == selectedID }) else {
            return
        }

        action.perform()
    }

    func handleEscape() {
        onDismiss()
    }

    private func moveSelection(by delta: Int) {
        guard !actions.isEmpty else {
            selectedID = nil
            return
        }

        guard let selectedID,
              let currentIndex = actions.firstIndex(where: { $0.id.rawValue == selectedID }) else {
            self.selectedID = actions.first?.id.rawValue
            return
        }

        let nextIndex = min(max(currentIndex + delta, 0), actions.count - 1)
        self.selectedID = actions[nextIndex].id.rawValue
    }
}
