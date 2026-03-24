import Foundation
import XCTest
@testable import ShortcutLauncher

@MainActor
final class ShortcutRepositoryTests: XCTestCase {
    private var rootURL: URL!
    private var fileManager: TestShortcutRepositoryFileManager!
    private let bundleIdentifier = "com.shiyang.shortcut-launcher"

    override func setUpWithError() throws {
        try super.setUpWithError()
        rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        fileManager = TestShortcutRepositoryFileManager(applicationSupportRoot: rootURL)
    }

    override func tearDownWithError() throws {
        if let rootURL {
            try? FileManager.default.removeItem(at: rootURL)
        }
        rootURL = nil
        fileManager = nil
        try super.tearDownWithError()
    }

    func test_user_record_replaces_builtin_by_id() async throws {
        let (repository, _) = makeRepository(builtin: builtinJSON, user: validUserJSON)

        let records = try await repository.load()

        XCTAssertEqual(records.first(where: { $0.id == "finder.copy" })?.shortcut, "Command+Shift+C")
    }

    func test_invalid_user_json_keeps_previous_valid_index() async throws {
        let (repository, loader) = makeRepository(builtin: builtinJSON, user: validUserJSON)
        _ = try await repository.load()
        loader.swapUserData(invalidJSON)

        let records = try await repository.reloadKeepingLastValid()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.id, "finder.copy")
    }

    func test_duplicate_user_ids_last_wins_and_logs() async throws {
        let (repository, _) = makeRepository(builtin: "[]", user: duplicateUserJSON)

        let records = try await repository.load()
        let containsDuplicateDiagnostic = await repository.diagnosticsContain("duplicate id")

        XCTAssertEqual(records.first(where: { $0.id == "finder.copy" })?.shortcut, "Command+Shift+C")
        XCTAssertTrue(containsDuplicateDiagnostic)
    }

    func test_canonical_user_override_path_is_fixed() async throws {
        let repository = await MainActor.run {
            ShortcutRepository(
                resourceLoader: InMemoryShortcutResourceLoader(builtin: builtinJSON, user: nil),
                diagnosticsStore: DiagnosticsStore()
            )
        }

        let url = await repository.userOverrideURL()

        XCTAssertEqual(
            url.path,
            NSString(string: "~/Library/Application Support/shortcut-launcher/shortcuts.user.json").expandingTildeInPath
        )
    }

    func test_valid_json_with_invalid_records_skips_only_bad_records_and_logs() async throws {
        let (repository, _) = makeRepository(builtin: builtinJSON, user: mixedValidityUserJSON)

        let records = try await repository.load()
        let containsInvalidRecordDiagnostic = await repository.diagnosticsContain("invalid record")

        XCTAssertEqual(records.count, 2)
        XCTAssertTrue(containsInvalidRecordDiagnostic)
    }

    func test_user_record_without_id_generates_stable_id() async throws {
        let (repository, _) = makeRepository(builtin: "[]", user: noIDUserJSON)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].id, "user.safari.close-tab.command-w")
        XCTAssertEqual(records[0].source, .user)
    }

    func test_seeded_builtin_record_without_id_loads_as_user_record() async throws {
        let userURL = makeUserOverrideURL()
        let repository = makeFileBackedRepository(builtin: noIDBuiltinJSON, userURL: userURL)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.source, .user)
        XCTAssertEqual(records.first?.action, "Copy")
    }

    func test_user_hints_field_is_loaded_as_search_tokens() async throws {
        let (repository, _) = makeRepository(builtin: "[]", user: hintsUserJSON)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].tokens ?? [], ["close tab", "关闭标签页"])
    }

    func test_user_record_without_id_matching_builtin_semantics_replaces_instead_of_duplicates() async throws {
        let (repository, _) = makeRepository(builtin: builtinJSON, user: noIDUserJSONMatchingBuiltin)

        let records = try await repository.load()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].source, .user)
    }

    func test_runtime_load_ignores_builtin_records_missing_from_existing_user_file() async throws {
        let userURL = makeUserOverrideURL()
        try write(userOnlyJSON, to: userURL)
        let repository = makeFileBackedRepository(builtin: builtinWithExtraRecordJSON, userURL: userURL)

        let records = try await repository.load()

        XCTAssertEqual(records.map(\.id), ["finder.copy"])
        XCTAssertEqual(records.first?.source, .user)
    }

    func test_load_recreates_missing_user_file_from_builtin_seed_and_uses_seeded_contents() async throws {
        let userURL = makeUserOverrideURL()
        let repository = makeFileBackedRepository(builtin: builtinJSON, userURL: userURL)

        let records = try await repository.load()
        let data = try Data(contentsOf: userURL)
        let json = try JSONSerialization.jsonObject(with: data) as? [[String: Any]]
        let first = try XCTUnwrap(json?.first)

        XCTAssertTrue(FileManager.default.fileExists(atPath: userURL.path))
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.source, .user)
        XCTAssertEqual(first["app"] as? String, "Finder")
        XCTAssertEqual(first["action"] as? String, "Copy")
        XCTAssertEqual(first["shortcut"] as? String, "Command+C")
        XCTAssertNil(first["id"])
    }

    @MainActor
    private func makeRepository(builtin: String, user: String?) -> (ShortcutRepository, InMemoryShortcutResourceLoader) {
        let loader = InMemoryShortcutResourceLoader(builtin: builtin, user: user)
        let repository = ShortcutRepository(
            resourceLoader: loader,
            diagnosticsStore: DiagnosticsStore(),
            fileManager: fileManager,
            bundleIdentifier: bundleIdentifier
        )
        return (repository, loader)
    }

    @MainActor
    private func makeFileBackedRepository(builtin: String, userURL: URL) -> ShortcutRepository {
        ShortcutRepository(
            resourceLoader: FileBackedShortcutResourceLoader(
                builtin: builtin,
                userURL: userURL,
                fileManager: fileManager
            ),
            diagnosticsStore: DiagnosticsStore(),
            fileManager: fileManager,
            bundleIdentifier: bundleIdentifier
        )
    }

    private func makeUserOverrideURL() -> URL {
        rootURL
            .appendingPathComponent("shortcut-launcher", isDirectory: true)
            .appendingPathComponent("shortcuts.user.json", isDirectory: false)
    }

    private func write(_ raw: String, to url: URL) throws {
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(raw.utf8).write(to: url)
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

private final class FileBackedShortcutResourceLoader: ShortcutResourceLoading {
    private let builtinPayload: Data
    private let userURL: URL
    private let fileManager: FileManager

    init(builtin: String, userURL: URL, fileManager: FileManager) {
        builtinPayload = Data(builtin.utf8)
        self.userURL = userURL
        self.fileManager = fileManager
    }

    func builtinData() throws -> Data {
        builtinPayload
    }

    func userOverrideData() throws -> Data? {
        guard fileManager.fileExists(atPath: userURL.path) else {
            return nil
        }

        return try Data(contentsOf: userURL)
    }
}

private final class TestShortcutRepositoryFileManager: FileManager {
    private let applicationSupportRoot: URL

    init(applicationSupportRoot: URL) {
        self.applicationSupportRoot = applicationSupportRoot
        super.init()
    }

    override func urls(for directory: SearchPathDirectory, in domainMask: SearchPathDomainMask) -> [URL] {
        if directory == .applicationSupportDirectory, domainMask == .userDomainMask {
            return [applicationSupportRoot]
        }

        return super.urls(for: directory, in: domainMask)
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

private let duplicateUserJSON = """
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

private let builtinWithExtraRecordJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+C",
    "tokens": ["copy item"]
  },
  {
    "id": "safari.close-tab",
    "app": "Safari",
    "bundleID": "com.apple.Safari",
    "action": "Close Tab",
    "shortcut": "Command+W",
    "tokens": ["close tab"]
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

private let userOnlyJSON = """
[
  {
    "id": "finder.copy",
    "app": "Finder",
    "bundleID": "com.apple.finder",
    "action": "Copy",
    "shortcut": "Command+Shift+C",
    "hints": ["copy item"]
  }
]
"""
