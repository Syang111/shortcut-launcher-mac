import Foundation

protocol ShortcutResourceLoading {
    func builtinData() throws -> Data
    func userOverrideData() throws -> Data?
}

actor ShortcutRepository {
    private static let appSupportFolderName = "shortcut-launcher"
    private let resourceLoader: ShortcutResourceLoading
    private let diagnosticsStore: DiagnosticsStore
    private let fileManager: FileManager
    private let bundleIdentifier: String
    private var lastSuccessfulRecords: [ShortcutRecord] = []

    init(
        resourceLoader: ShortcutResourceLoading? = nil,
        diagnosticsStore: DiagnosticsStore,
        bundle: Bundle = .main,
        fileManager: FileManager = .default,
        bundleIdentifier: String? = nil
    ) {
        let resolvedBundleIdentifier = bundleIdentifier
            ?? bundle.bundleIdentifier
            ?? "com.shiyang.shortcut-launcher"

        self.diagnosticsStore = diagnosticsStore
        self.fileManager = fileManager
        self.bundleIdentifier = resolvedBundleIdentifier

        if let resourceLoader {
            self.resourceLoader = resourceLoader
        } else {
            self.resourceLoader = BundleShortcutResourceLoader(
                bundle: bundle,
                userOverrideURL: Self.makeUserOverrideURL(
                    fileManager: fileManager,
                    bundleIdentifier: resolvedBundleIdentifier
                )
            )
        }
    }

    func userOverrideURL() -> URL {
        Self.makeUserOverrideURL(fileManager: fileManager, bundleIdentifier: bundleIdentifier)
    }

    func ensureUserOverrideFileExists() throws -> URL {
        let url = userOverrideURL()
        try migrateLegacyUserOverrideFileIfNeeded(to: url)
        let directoryURL = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        if !fileManager.fileExists(atPath: url.path) {
            try makeInitialUserOverrideContents().write(to: url, options: .atomic)
        }

        return url
    }

    func load() async throws -> [ShortcutRecord] {
        let records = try await loadMergedRecords(keepLastValidOnInvalidUserJSON: false)
        lastSuccessfulRecords = records
        return records
    }

    func reloadKeepingLastValid() async throws -> [ShortcutRecord] {
        let records = try await loadMergedRecords(keepLastValidOnInvalidUserJSON: true)
        lastSuccessfulRecords = records
        return records
    }

    func diagnosticsContain(_ snippet: String) async -> Bool {
        await diagnosticsStore.contains(snippet)
    }

    private func loadMergedRecords(keepLastValidOnInvalidUserJSON: Bool) async throws -> [ShortcutRecord] {
        let userPath = userOverrideURL().path
        do {
            try migrateLegacyUserOverrideFileIfNeeded(to: userOverrideURL())
        } catch {
            await recordDiagnostic(
                level: .warning,
                message: "failed to migrate legacy user shortcuts path: \(error.localizedDescription)",
                sourcePath: userPath
            )
        }

        let builtinRecords = try await loadRecords(
            from: try resourceLoader.builtinData(),
            source: .builtin,
            sourcePath: "builtin"
        )

        let userRecords: [ShortcutRecord]

        do {
            if let userData = try resourceLoader.userOverrideData() {
                userRecords = try await loadRecords(
                    from: userData,
                    source: .user,
                    sourcePath: userPath
                )
            } else {
                userRecords = []
            }
        } catch let error as RepositoryError {
            if keepLastValidOnInvalidUserJSON,
               case .invalidJSON = error,
               !lastSuccessfulRecords.isEmpty {
                await recordDiagnostic(
                    level: .error,
                    message: error.diagnosticMessage,
                    sourcePath: userPath
                )
                return lastSuccessfulRecords
            }
            throw error
        }

        let merged = mergeRecords(builtinRecords: builtinRecords, userRecords: userRecords)
        await recordDiagnostic(
            level: .info,
            message: "load completed with \(merged.count) records",
            sourcePath: userPath
        )
        return merged
    }

    private func loadRecords(
        from data: Data,
        source: ShortcutSource,
        sourcePath: String
    ) async throws -> [ShortcutRecord] {
        let rawRecords = try decodeRecords(from: data, sourcePath: sourcePath)
        let deduplicated = await deduplicate(rawRecords, sourcePath: sourcePath)

        var validRecords: [ShortcutRecord] = []
        for indexedRecord in deduplicated {
            do {
                let record = try validate(indexedRecord.dto, source: source)
                validRecords.append(record)
            } catch let error as RepositoryError {
                await recordDiagnostic(
                    level: .warning,
                    message: "invalid record: \(error.diagnosticMessage)",
                    sourcePath: sourcePath,
                    recordIndex: indexedRecord.index
                )
            }
        }

        return validRecords
    }

    private func decodeRecords(from data: Data, sourcePath: String) throws -> [ShortcutRecordDTO] {
        do {
            return try JSONDecoder().decode([ShortcutRecordDTO].self, from: data)
        } catch {
            throw RepositoryError.invalidJSON("invalid JSON in \(sourcePath): \(error.localizedDescription)")
        }
    }

    private func deduplicate(
        _ records: [ShortcutRecordDTO],
        sourcePath: String
    ) async -> [IndexedRecordDTO] {
        var orderedRecords: [IndexedRecordDTO] = []
        var positionByID: [String: Int] = [:]

        for (index, record) in records.enumerated() {
            let trimmedID = (record.id ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

            if !trimmedID.isEmpty, let existingIndex = positionByID[trimmedID] {
                orderedRecords[existingIndex] = IndexedRecordDTO(index: index, dto: record)
                await recordDiagnostic(
                    level: .warning,
                    message: "duplicate id '\(trimmedID)' resolved by last record wins",
                    sourcePath: sourcePath,
                    recordIndex: index
                )
                continue
            }

            if !trimmedID.isEmpty {
                positionByID[trimmedID] = orderedRecords.count
            }

            orderedRecords.append(IndexedRecordDTO(index: index, dto: record))
        }

        return orderedRecords
    }

    private func validate(_ dto: ShortcutRecordDTO, source: ShortcutSource) throws -> ShortcutRecord {
        let app = try requireNonEmpty(dto.app, field: "app")
        let action = try requireNonEmpty(dto.action, field: "action")
        let shortcut = try requireNonEmpty(dto.shortcut, field: "shortcut")
        let id = try resolveID(
            dto.id,
            source: source,
            app: app,
            action: action,
            shortcut: shortcut
        )
        let bundleID = try normalizeOptional(dto.bundleID, field: "bundleID")
        let tokens: [String]?
        if let hints = dto.hints {
            tokens = try normalizeOptionalArray(hints, field: "hints")
        } else {
            tokens = try normalizeOptionalArray(dto.tokens, field: "tokens")
        }
        let category = try normalizeOptional(dto.category, field: "category")

        _ = try ShortcutKeyChord.parse(shortcut)

        return ShortcutRecord(
            id: id,
            app: app,
            bundleID: bundleID,
            action: action,
            shortcut: shortcut,
            tokens: tokens,
            category: category,
            source: source
        )
    }

    private func requireNonEmpty(_ value: String, field: String) throws -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw RepositoryError.invalidRecord("field '\(field)' must be a non-empty string")
        }
        return trimmed
    }

    private func resolveID(
        _ rawID: String?,
        source: ShortcutSource,
        app: String,
        action: String,
        shortcut: String
    ) throws -> String {
        let trimmedID = (rawID ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmedID.isEmpty {
            return trimmedID
        }

        if source == .builtin {
            throw RepositoryError.invalidRecord("field 'id' must be a non-empty string")
        }

        return makeGeneratedUserID(app: app, action: action, shortcut: shortcut)
    }

    private func makeGeneratedUserID(app: String, action: String, shortcut: String) -> String {
        let appPart = makeIDComponent(app, fallback: "app")
        let actionPart = makeIDComponent(action, fallback: "action")
        let shortcutPart = makeIDComponent(shortcut, fallback: "shortcut")
        return "user.\(appPart).\(actionPart).\(shortcutPart)"
    }

    private func makeIDComponent(_ raw: String, fallback: String) -> String {
        let normalized = QueryNormalizer.normalize(raw)
        guard !normalized.isEmpty else {
            return fallback
        }

        let joined = normalized
            .split(separator: " ")
            .map(String.init)
            .joined(separator: "-")

        if joined.isEmpty {
            return fallback
        }

        return String(joined.prefix(48))
    }

    private func normalizeOptional(_ value: String?, field: String) throws -> String? {
        guard let value else {
            return nil
        }

        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw RepositoryError.invalidRecord("field '\(field)' must be null or a non-empty string")
        }

        return trimmed
    }

    private func normalizeOptionalArray(_ values: [String]?, field: String) throws -> [String]? {
        guard let values else {
            return nil
        }

        let normalized = values.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard normalized.allSatisfy({ !$0.isEmpty }) else {
            throw RepositoryError.invalidRecord("field '\(field)' must contain only non-empty strings")
        }

        return normalized
    }

    private func mergeRecords(
        builtinRecords: [ShortcutRecord],
        userRecords: [ShortcutRecord]
    ) -> [ShortcutRecord] {
        var merged = builtinRecords
        var positionsByID = Dictionary(
            uniqueKeysWithValues: builtinRecords.enumerated().map { ($1.id, $0) }
        )
        var positionsBySemanticKey = Dictionary(
            uniqueKeysWithValues: builtinRecords.enumerated().map { (makeSemanticMergeKey(for: $1), $0) }
        )

        for userRecord in userRecords {
            if let existingIndex = positionsByID[userRecord.id] {
                let previousSemanticKey = makeSemanticMergeKey(for: merged[existingIndex])
                merged[existingIndex] = userRecord
                positionsBySemanticKey.removeValue(forKey: previousSemanticKey)
                positionsBySemanticKey[makeSemanticMergeKey(for: userRecord)] = existingIndex
            } else if let existingIndex = positionsBySemanticKey[makeSemanticMergeKey(for: userRecord)] {
                merged[existingIndex] = userRecord
                positionsByID[userRecord.id] = existingIndex
                positionsBySemanticKey[makeSemanticMergeKey(for: userRecord)] = existingIndex
            } else {
                positionsByID[userRecord.id] = merged.count
                positionsBySemanticKey[makeSemanticMergeKey(for: userRecord)] = merged.count
                merged.append(userRecord)
            }
        }

        return merged
    }

    private func recordDiagnostic(
        level: DiagnosticLevel,
        message: String,
        sourcePath: String? = nil,
        recordIndex: Int? = nil
    ) async {
        let entry = DiagnosticEntry(
            level: level,
            message: message,
            sourcePath: sourcePath,
            recordIndex: recordIndex
        )
        await diagnosticsStore.record(entry)
    }

    private static func makeUserOverrideURL(fileManager: FileManager, bundleIdentifier: String) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)
        let folderName = bundleIdentifier == "com.shiyang.shortcut-launcher"
            ? appSupportFolderName
            : bundleIdentifier

        return baseURL
            .appendingPathComponent(folderName, isDirectory: true)
            .appendingPathComponent("shortcuts.user.json", isDirectory: false)
    }

    private static func makeLegacyUserOverrideURL(fileManager: FileManager, bundleIdentifier: String) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSString(string: "~/Library/Application Support").expandingTildeInPath)

        return baseURL
            .appendingPathComponent(bundleIdentifier, isDirectory: true)
            .appendingPathComponent("shortcuts.user.json", isDirectory: false)
    }

    private func migrateLegacyUserOverrideFileIfNeeded(to url: URL) throws {
        guard !fileManager.fileExists(atPath: url.path) else {
            return
        }

        let legacyURL = Self.makeLegacyUserOverrideURL(fileManager: fileManager, bundleIdentifier: bundleIdentifier)
        guard fileManager.fileExists(atPath: legacyURL.path) else {
            return
        }

        let directoryURL = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        do {
            try fileManager.moveItem(at: legacyURL, to: url)
        } catch {
            let data = try Data(contentsOf: legacyURL)
            try data.write(to: url, options: .atomic)
        }
    }

    private func makeInitialUserOverrideContents() throws -> Data {
        let builtinData = try resourceLoader.builtinData()
        guard let builtinRecords = try? JSONDecoder().decode([ShortcutRecordDTO].self, from: builtinData) else {
            return Data("[]".utf8)
        }

        let canonicalRecords = builtinRecords.map { record in
            CanonicalUserShortcutRecord(
                app: record.app,
                action: record.action,
                shortcut: record.shortcut,
                hints: record.hints ?? record.tokens
            )
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(canonicalRecords)
    }

    private func makeSemanticMergeKey(for record: ShortcutRecord) -> String {
        [
            QueryNormalizer.normalize(record.app),
            QueryNormalizer.normalize(record.action),
            QueryNormalizer.normalize(record.shortcut)
        ].joined(separator: "|")
    }
}

private struct IndexedRecordDTO {
    let index: Int
    let dto: ShortcutRecordDTO
}

private struct CanonicalUserShortcutRecord: Codable {
    let app: String
    let action: String
    let shortcut: String
    let hints: [String]?
}

private struct BundleShortcutResourceLoader: ShortcutResourceLoading {
    let bundle: Bundle
    let userOverrideURL: URL

    func builtinData() throws -> Data {
        guard let url = bundle.url(forResource: "shortcuts.builtin", withExtension: "json") else {
            throw RepositoryError.missingBuiltinResource
        }

        return try Data(contentsOf: url)
    }

    func userOverrideData() throws -> Data? {
        guard FileManager.default.fileExists(atPath: userOverrideURL.path) else {
            return nil
        }

        return try Data(contentsOf: userOverrideURL)
    }
}

private extension RepositoryError {
    var diagnosticMessage: String {
        switch self {
        case .missingBuiltinResource:
            return "missing built-in shortcuts resource"
        case .invalidJSON(let message):
            return message
        case .invalidRecord(let message):
            return message
        }
    }
}
