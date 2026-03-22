import Foundation

enum DiagnosticLevel: String {
    case info
    case warning
    case error
}

struct DiagnosticEntry: Identifiable, Equatable {
    let id: UUID
    let level: DiagnosticLevel
    let message: String
    let sourcePath: String?
    let recordIndex: Int?

    init(
        id: UUID = UUID(),
        level: DiagnosticLevel,
        message: String,
        sourcePath: String? = nil,
        recordIndex: Int? = nil
    ) {
        self.id = id
        self.level = level
        self.message = message
        self.sourcePath = sourcePath
        self.recordIndex = recordIndex
    }
}
