import Foundation

enum SyncError: LocalizedError {
    case unavailable

    var errorDescription: String? { "iCloud Drive is turned off on this Mac." }
}

actor CloudFolder {
    static let iCloudDrive = URL.homeDirectory.appending(path: "Library/Mobile Documents/com~apple~CloudDocs")

    private let parent: URL
    private var folder: URL { parent.appending(path: "Deadline") }

    init(parent: URL = CloudFolder.iCloudDrive) {
        self.parent = parent
    }

    func sync(_ local: [TaskTimer]) throws -> [TaskTimer] {
        let files = FileManager.default
        guard files.fileExists(atPath: parent.path) else { throw SyncError.unavailable }
        try files.createDirectory(at: folder, withIntermediateDirectories: true)

        let mine = Dictionary(uniqueKeysWithValues: local.map { ($0.id, $0) })
        var newer: [TaskTimer] = []
        var settled = Set<UUID>()
        for file in try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        where file.pathExtension == "json" {
            guard let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent) else { continue }
            guard let remote = read(file), remote.id == id else {
                settled.insert(id)
                continue
            }
            if let own = mine[id], own.version >= remote.version {
                if own.version == remote.version { settled.insert(id) }
            } else {
                newer.append(remote)
                settled.insert(id)
            }
        }
        for timer in local where !settled.contains(timer.id) {
            try write(timer)
        }
        return newer
    }

    private func read(_ file: URL) -> TaskTimer? {
        let conflicts = NSFileVersion.unresolvedConflictVersionsOfItem(at: file) ?? []
        let candidates = ([file] + conflicts.map(\.url)).compactMap(decode)
        guard let newest = candidates.max(by: { $0.version < $1.version }) else { return nil }
        if !conflicts.isEmpty, (try? write(newest)) != nil {
            conflicts.forEach { $0.isResolved = true }
            try? NSFileVersion.removeOtherVersionsOfItem(at: file)
        }
        return newest
    }

    private func decode(_ file: URL) -> TaskTimer? {
        var data: Data?
        NSFileCoordinator().coordinate(readingItemAt: file, error: nil) { data = try? Data(contentsOf: $0) }
        return data.flatMap { try? JSONDecoder().decode(TaskTimer.self, from: $0) }
    }

    private func write(_ timer: TaskTimer) throws {
        let data = try JSONEncoder().encode(timer)
        let file = folder.appending(path: "\(timer.id.uuidString).json")
        var coordinationError: NSError?
        var result: Result<Void, Error> = .success(())
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &coordinationError) { url in
            result = Result { try data.write(to: url, options: .atomic) }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
    }
}
