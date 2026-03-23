import Dispatch
import Foundation

protocol SearchIndexReloadCoordinating {
    func userOverrideURL() async -> URL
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
    private var directoryFileDescriptor: CInt = -1
    private var source: DispatchSourceFileSystemObject?
    private var pendingReloadTask: Task<Void, Never>?

    func start(url: URL, onChange: @escaping @Sendable () -> Void) {
        stop()

        let directoryURL = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)

        let descriptor = open(directoryURL.path, O_EVTONLY)
        guard descriptor >= 0 else {
            return
        }

        directoryFileDescriptor = descriptor

        let eventMask: DispatchSource.FileSystemEvent = [.write, .rename, .delete, .extend, .attrib]
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: eventMask,
            queue: DispatchQueue.global(qos: .utility)
        )

        source.setEventHandler { [weak self] in
            self?.scheduleReload(onChange: onChange)
        }
        source.setCancelHandler { [weak self] in
            guard let self else {
                return
            }

            if self.directoryFileDescriptor >= 0 {
                close(self.directoryFileDescriptor)
                self.directoryFileDescriptor = -1
            }
        }

        self.source = source
        source.resume()
    }

    func stop() {
        pendingReloadTask?.cancel()
        pendingReloadTask = nil
        source?.cancel()
        source = nil
    }

    private func scheduleReload(onChange: @escaping @Sendable () -> Void) {
        pendingReloadTask?.cancel()
        pendingReloadTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else {
                return
            }

            onChange()
        }
    }

    deinit {
        stop()
    }
}
