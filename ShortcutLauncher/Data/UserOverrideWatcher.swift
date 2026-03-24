import Dispatch
import Foundation

protocol SearchIndexReloadCoordinating {
    func userOverrideURL() async -> URL
    func ensureUserOverrideFileExists() async throws -> URL
    func loadInitialIndex() async throws
    func reloadKeepingLastValid() async throws
}

protocol FileWatching: AnyObject {
    func start(url: URL, onChange: @escaping @Sendable () -> Void)
    func stop()
}

actor ReloadCoordinator: SearchIndexReloadCoordinating {
    private let repository: ShortcutRepository
    @MainActor private let viewModel: SearchViewModel

    init(repository: ShortcutRepository, viewModel: SearchViewModel) {
        self.repository = repository
        self.viewModel = viewModel
    }

    func userOverrideURL() async -> URL {
        await repository.userOverrideURL()
    }

    func ensureUserOverrideFileExists() async throws -> URL {
        try await repository.ensureUserOverrideFileExists()
    }

    func loadInitialIndex() async throws {
        let records = try await repository.load()
        try await apply(records: records)
    }

    func reloadKeepingLastValid() async throws {
        let records = try await repository.reloadKeepingLastValid()
        try await apply(records: records)
    }

    func currentResults(for query: String) async -> [ShortcutRecord] {
        await MainActor.run {
            viewModel.updateQuery(query)
            return viewModel.results
        }
    }

    private func apply(records: [ShortcutRecord]) async throws {
        let index = try SearchIndex(records: records)
        await viewModel.applyReload(newIndex: index)
    }
}

final class UserOverrideWatcher: FileWatching {
    private struct ObservedFileState: Equatable {
        let exists: Bool
        let modificationDate: Date?
        let fileSize: UInt64?
    }

    private let fileManager: FileManager
    private let stateQueue = DispatchQueue(label: "com.shiyang.shortcutlauncher.user-override-watcher")
    private let queueKey = DispatchSpecificKey<Void>()
    private var source: DispatchSourceFileSystemObject?
    private var pendingReloadWorkItem: DispatchWorkItem?
    private var observedFileURL: URL?
    private var lastObservedFileState: ObservedFileState?
    private var generation: UInt64 = 0

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        stateQueue.setSpecific(key: queueKey, value: ())
    }

    func start(url: URL, onChange: @escaping @Sendable () -> Void) {
        withStateSync {
            startLocked(url: url, onChange: onChange)
        }
    }

    func stop() {
        withStateSync {
            stopLocked()
        }
    }

    private func scheduleReload(
        expectedGeneration: UInt64,
        onChange: @escaping @Sendable () -> Void
    ) {
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else {
                return
            }

            guard self.generation == expectedGeneration else {
                return
            }

            guard let observedFileURL = self.observedFileURL else {
                return
            }

            let nextFileState = self.fileState(for: observedFileURL)
            guard nextFileState != self.lastObservedFileState else {
                return
            }

            self.lastObservedFileState = nextFileState
            onChange()
        }

        let schedulingState = withStateSync { () -> (DispatchWorkItem?, Bool) in
            guard generation == expectedGeneration else {
                return (nil, false)
            }

            let previousWorkItem = pendingReloadWorkItem
            pendingReloadWorkItem = workItem
            return (previousWorkItem, true)
        }

        guard schedulingState.1 else {
            workItem.cancel()
            return
        }

        schedulingState.0?.cancel()
        stateQueue.asyncAfter(deadline: .now() + .milliseconds(300), execute: workItem)
    }

    private func fileState(for url: URL) -> ObservedFileState {
        guard fileManager.fileExists(atPath: url.path),
              let attributes = try? fileManager.attributesOfItem(atPath: url.path) else {
            return ObservedFileState(exists: false, modificationDate: nil, fileSize: nil)
        }

        return ObservedFileState(
            exists: true,
            modificationDate: attributes[.modificationDate] as? Date,
            fileSize: attributes[.size] as? UInt64
        )
    }

    deinit {
        stop()
    }

    private func withStateSync<T>(_ body: () -> T) -> T {
        if DispatchQueue.getSpecific(key: queueKey) != nil {
            return body()
        }
        return stateQueue.sync(execute: body)
    }

    private func startLocked(url: URL, onChange: @escaping @Sendable () -> Void) {
        stopLocked()
        let initialFileState = fileState(for: url)

        let directoryURL = url.deletingLastPathComponent()
        try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let descriptor = open(directoryURL.path, O_EVTONLY)
        guard descriptor >= 0 else {
            return
        }

        let eventMask: DispatchSource.FileSystemEvent = [.write, .rename, .delete, .extend, .attrib]
        let nextGeneration = generation
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: eventMask,
            queue: stateQueue
        )

        source.setEventHandler { [weak self] in
            self?.scheduleReload(expectedGeneration: nextGeneration, onChange: onChange)
        }
        source.setCancelHandler {
            close(descriptor)
        }

        observedFileURL = url
        lastObservedFileState = initialFileState
        self.source = source
        source.resume()
    }

    private func stopLocked() {
        generation &+= 1
        pendingReloadWorkItem?.cancel()
        pendingReloadWorkItem = nil
        source?.cancel()
        source = nil
        observedFileURL = nil
        lastObservedFileState = nil
    }
}
