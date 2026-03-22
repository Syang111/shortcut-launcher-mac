import Combine

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query = ""
    @Published private(set) var results: [ShortcutRecord] = []
    @Published private(set) var selectedID: String?

    private var index: SearchIndex

    init(index: SearchIndex) {
        self.index = index
    }

    func updateQuery(_ query: String) {
        self.query = query
        results = index.search(query)
        selectedID = results.first?.id
    }

    func moveSelectionDown() {
        moveSelection(by: 1)
    }

    func moveSelectionUp() {
        moveSelection(by: -1)
    }

    func handleReturn() {
    }

    func resetForDismiss() {
        query = ""
        results = []
        selectedID = nil
    }

    func applyReload(newIndex: SearchIndex) {
        let preservedSelection = selectedID
        index = newIndex
        results = index.search(query)

        guard !results.isEmpty else {
            selectedID = nil
            return
        }

        if let preservedSelection,
           results.contains(where: { $0.id == preservedSelection }) {
            selectedID = preservedSelection
            return
        }

        selectedID = results.first?.id
    }

    private func moveSelection(by delta: Int) {
        guard !results.isEmpty else {
            selectedID = nil
            return
        }

        guard let selectedID,
              let currentIndex = results.firstIndex(where: { $0.id == selectedID }) else {
            self.selectedID = results.first?.id
            return
        }

        let nextIndex = min(max(currentIndex + delta, 0), results.count - 1)
        self.selectedID = results[nextIndex].id
    }
}
