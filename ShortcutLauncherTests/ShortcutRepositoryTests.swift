import Foundation
import XCTest
@testable import ShortcutLauncher

final class ShortcutRepositoryTests: XCTestCase {
    func test_user_record_replaces_builtin_by_id() async throws {
        let (repository, _) = await makeRepository(builtin: builtinJSON, user: validUserJSON)

        let records = try await repository.load()

        XCTAssertEqual(records.first(where: { $0.id == "finder.copy" })?.shortcut, "Command+Shift+C")
    }

    func test_invalid_user_json_keeps_previous_valid_index() async throws {
        let (repository, loader) = await makeRepository(builtin: builtinJSON, user: validUserJSON)
        _ = try await repository.load()
        loader.swapUserData(invalidJSON)

        let records = try await repository.reloadKeepingLastValid()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.id, "finder.copy")
    }

    func test_duplicate_ids_last_wins_and_logs() async throws {
        let (repository, _) = await makeRepository(builtin: duplicateBuiltinJSON, user: nil)

        let records = try await repository.load()
        let containsDuplicateDiagnostic = await repository.diagnosticsContain("duplicate id")

        XCTAssertEqual(records.first(where: { $0.id == "finder.copy" })?.shortcut, "Command+Shift+C")
        XCTAssertTrue(containsDuplicateDiagnostic)
    }

    func test_canonical_user_override_path_is_fixed() async throws {
        let (repository, _) = await makeRepository(builtin: builtinJSON, user: nil)

        let url = await repository.userOverrideURL()

        XCTAssertEqual(
            url.path,
            NSString(string: "~/Library/Application Support/shortcut-launcher/shortcuts.user.json").expandingTildeInPath
        )
    }

    func test_valid_json_with_invalid_records_skips_only_bad_records_and_logs() async throws {
        let (repository, _) = await makeRepository(builtin: builtinJSON, user: mixedValidityUserJSON)

        let records = try await repository.load()
        let containsInvalidRecordDiagnostic = await repository.diagnosticsContain("invalid record")

        XCTAssertEqual(records.count, 2)
        XCTAssertTrue(containsInvalidRecordDiagnostic)
    }

    func test_user_record_without_id_generates_stable_id() async throws {
        let (repository, _) = await makeRepository(builtin: "[]", user: noIDUserJSON)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].id, "user.safari.close-tab.command-w")
        XCTAssertEqual(records[0].source, .user)
    }

    func test_builtin_record_without_id_is_invalid_and_skipped() async throws {
        let (repository, _) = await makeRepository(builtin: noIDBuiltinJSON, user: nil)

        let records = try await repository.load()
        let containsInvalidRecordDiagnostic = await repository.diagnosticsContain("field 'id' must be a non-empty string")

        XCTAssertEqual(records.count, 0)
        XCTAssertTrue(containsInvalidRecordDiagnostic)
    }

    func test_user_hints_field_is_loaded_as_search_tokens() async throws {
        let (repository, _) = await makeRepository(builtin: "[]", user: hintsUserJSON)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].tokens ?? [], ["close tab", "关闭标签页"])
    }

    func test_user_record_without_id_matching_builtin_semantics_replaces_instead_of_duplicates() async throws {
        let (repository, _) = await makeRepository(builtin: builtinJSON, user: noIDUserJSONMatchingBuiltin)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].source, .user)
    }

    @MainActor
    private func makeRepository(builtin: String, user: String?) -> (ShortcutRepository, InMemoryShortcutResourceLoader) {
        let loader = InMemoryShortcutResourceLoader(builtin: builtin, user: user)
        let repository = ShortcutRepository(resourceLoader: loader, diagnosticsStore: DiagnosticsStore())
        return (repository, loader)
    }
}

private final class InMemoryShortcutResourceLoader: ShortcutResourceLoading {
    private var builtinPayload: Data
    private var userPayload: Data?

    init(builtin: String, user: String?) {
        self.builtinPayload = Data(builtin.utf8)
        self.userPayload = user.map { Data($0.utf8) }
    }

    func builtinData() throws -> Data {
        builtinPayload
    }

    func userOverrideData() throws -> Data? {
        userPayload
    }

    func swapUserData(_ raw: String?) {
        userPayload = raw.map { Data($0.utf8) }
    }
}

private let builtinJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C",
    "tokens": ["copy item"]
  }
]
"""

private let validUserJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+Shift+C",
    "tokens": ["copy item"]
  }
]
"""

private let invalidJSON = """
[
  {
    "id": "finder.copy",
"""

private let duplicateBuiltinJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C"
  },
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy Again",
    "shortcut": "Command+Shift+C"
  }
]
"""

private let mixedValidityUserJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+Shift+C"
  },
  {
    "id": "broken.record",
    "app": "Broken",
    "bundleID": "com.example.broken",
    "action": "Broken Shortcut",
    "shortcut": ""
  },
  {
    "id": "finder.paste",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Paste",
    "shortcut": "Command+V"
  }
]
"""

private let noIDUserJSON = """
[
  {
    "app": "Safari",
    "bundleID": "com.apple.Safari",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "tokens": ["close tab"]
  }
]
"""

private let noIDBuiltinJSON = """
[
  {
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C"
  }
]
"""

private let hintsUserJSON = """
[
  {
    "app": "Safari",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "hints": ["close tab", "关闭标签页"]
  }
]
"""

private let noIDUserJSONMatchingBuiltin = """
[
  {
    "app": "Finder",
    "action": "Copy",
    "shortcut": "Command+C",
    "hints": ["copy item"]
  }
]
"""
