import Foundation

enum RepositoryError: Error, Equatable {
    case missingBuiltinResource
    case invalidJSON(String)
    case invalidRecord(String)
}
