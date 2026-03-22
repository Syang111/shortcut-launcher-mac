import Combine
import Foundation

@MainActor
final class DiagnosticsStore: ObservableObject {
    @Published private(set) var entries: [DiagnosticEntry] = []

    func record(_ entry: DiagnosticEntry) {
        entries.append(entry)
    }

    func contains(_ snippet: String) -> Bool {
        entries.contains { $0.message.localizedCaseInsensitiveContains(snippet) }
    }
}
