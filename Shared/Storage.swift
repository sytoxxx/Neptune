import Foundation

struct Storage {
    let root: URL
    init() throws {
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Neptune", isDirectory: true)
        try self.init(root: directory)
    }

    init(root: URL) throws {
        self.root = root
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try protect(root)
    }
    func protect(_ url: URL) throws {
        #if os(iOS) || os(watchOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path)
        var u = url; var values = URLResourceValues(); values.isExcludedFromBackup = true; try u.setResourceValues(values)
        #endif
    }
    func url(_ name: String) -> URL { root.appendingPathComponent(name) }
    func original(_ d: Document) -> URL { url("\(d.id.uuidString).\(d.ext)") }
    func package(_ d: Document) -> URL { url("\(d.id.uuidString)-\(d.revision).neptune") }
    func directory(_ id: UUID) -> URL { url(id.uuidString) }
    /// Call at launch, before starting imports or receiving files.
    func removeAbandonedWork() {
        guard let entries = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
        for entry in entries {
            let stem = entry.deletingPathExtension().lastPathComponent
            let parts = stem.split(separator: "-", maxSplits: 1)
            guard parts.count == 2, UUID(uuidString: String(parts[1])) != nil else { continue }
            let expectedExtension = ["render": "", "stage": "", "archive": "tmp"][String(parts[0])]
            guard expectedExtension == entry.pathExtension else { continue }
            try? FileManager.default.removeItem(at: entry)
        }
    }

    /// Treat only a missing file as absent. Protection and permission errors must stop startup.
    private func bytes(at path: URL) throws -> Data? {
        do { return try Data(contentsOf: path) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return nil }
    }

    private func write(_ data: Data, to path: URL) throws {
        #if os(iOS) || os(watchOS)
        try data.write(to: path, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try data.write(to: path, options: .atomic)
        #endif
    }

    func load<T: Decodable>(_ type: T.Type, _ name: String, fallback: T) throws -> (state: T, recovered: Bool) {
        let path = url(name)
        let primary = try bytes(at: path)
        let decoder = JSONDecoder()
        if let primary, let state = try? decoder.decode(type, from: primary) {
            return (state, false)
        }

        let backup = try bytes(at: path.appendingPathExtension("backup"))
        if primary == nil && backup == nil { return (fallback, false) }
        guard let backup, let state = try? decoder.decode(type, from: backup) else {
            throw MetadataError.unreadable
        }
        // Keep the original bytes, including metadata written by a possibly newer app.
        if let primary {
            try write(primary, to: url("\(name).\(UUID().uuidString).unreadable"))
        }
        try write(backup, to: path)
        return (state, true)
    }

    /// Advance the recovery snapshot before deleting files referenced by older metadata.
    func checkpoint<T: Codable>(_ value: T, _ name: String) throws {
        let path = url(name)
        let data = try JSONEncoder().encode(value)
        try write(data, to: path.appendingPathExtension("backup"))
    }

    func save<T: Codable>(_ value: T, _ name: String) throws {
        let data = try JSONEncoder().encode(value)
        let path = url(name)
        let backup = path.appendingPathExtension("backup")
        if let previous = try bytes(at: path) {
            guard (try? JSONDecoder().decode(T.self, from: previous)) != nil else { throw MetadataError.unreadable }
            // Finish rotating the last valid version before publishing the replacement.
            try write(previous, to: backup)
        } else {
            guard try bytes(at: backup) == nil else { throw MetadataError.unreadable }
            try write(data, to: backup)
        }
        try write(data, to: path)
    }
}

private enum MetadataError: LocalizedError {
    case unreadable
    var errorDescription: String? {
        "Neptune could not read the library metadata. Your files have been preserved. Library changes are paused until the metadata can be recovered."
    }
}
