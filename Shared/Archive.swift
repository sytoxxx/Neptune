import Foundation

// Length-prefixed manifest and JPEG tiles in canonical order. Never trusts archive paths.
enum Archive {
    static let maxBytes: Int64 = 150 * 1024 * 1024
    static let magic = Data("NEPTUNE2".utf8)
    private static let table: [UInt32] = (0..<256).map { value in
        (0..<8).reduce(UInt32(value)) { crc, _ in (crc & 1) == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1 }
    }
    static func checksum(_ data: Data) -> UInt32 {
        data.reduce(UInt32.max) { crc, byte in (crc >> 8) ^ table[Int((crc ^ UInt32(byte)) & 255)] } ^ UInt32.max
    }
    static func write(_ manifest: Manifest, tiles: URL, to output: URL) throws {
        guard manifest.valid else { throw NeptuneError.invalid }
        let fm = FileManager.default
        let staging = output.deletingLastPathComponent().appendingPathComponent("archive-\(UUID().uuidString).tmp")
        defer { try? fm.removeItem(at: staging) }
        guard fm.createFile(atPath: staging.path, contents: nil) else { throw NeptuneError.invalid }
        let handle = try FileHandle(forWritingTo: staging)
        defer { try? handle.close() }
        var total = 0
        func put(_ data: Data) throws {
            total += data.count + 8
            guard data.count <= 2_000_000, Int64(total) <= maxBytes else { throw NeptuneError.limit }
            var size = UInt32(data.count).bigEndian
            try handle.write(contentsOf: Data(bytes: &size, count: 4)); try handle.write(contentsOf: data)
            var crc = checksum(data).bigEndian; try handle.write(contentsOf: Data(bytes: &crc, count: 4))
        }
        try handle.write(contentsOf: magic)
        try put(JSONEncoder().encode(manifest))
        for name in manifest.filenames { try put(Data(contentsOf: tiles.appendingPathComponent(name))) }
        try handle.synchronize()
        if fm.fileExists(atPath: output.path) {
            _ = try fm.replaceItemAt(output, withItemAt: staging)
        } else {
            try fm.moveItem(at: staging, to: output)
        }
    }
    static func unpack(_ input: URL, to directory: URL) throws -> Manifest {
        let fm = FileManager.default
        let size = (try fm.attributesOfItem(atPath: input.path)[.size] as? NSNumber)?.int64Value ?? 0
        guard size <= maxBytes + 8 else { throw NeptuneError.limit }
        let h = try FileHandle(forReadingFrom: input); defer { try? h.close() }
        func read(_ count: Int) throws -> Data {
            guard let d = try h.read(upToCount: count), d.count == count else { throw NeptuneError.invalid }; return d
        }
        func record() throws -> Data {
            let n = try read(4).reduce(0) { ($0 << 8) | Int($1) }
            guard n > 0 && n <= 2_000_000 else { throw NeptuneError.limit }; let data = try read(n)
            let crc = try read(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
            guard checksum(data) == crc else { throw NeptuneError.invalid }; return data
        }
        guard try read(8) == magic else { throw NeptuneError.invalid }
        let manifest = try JSONDecoder().decode(Manifest.self, from: record())
        guard manifest.valid else { throw NeptuneError.invalid }
        try fm.createDirectory(at: directory, withIntermediateDirectories: false)
        do {
            for name in manifest.filenames {
                let data = try record()
                guard data.starts(with: [0xff,0xd8]), data.suffix(2) == Data([0xff,0xd9]) else { throw NeptuneError.invalid }
                try data.write(to: directory.appendingPathComponent(name), options: .atomic)
            }
            guard (try h.read(upToCount: 1) ?? Data()).isEmpty else { throw NeptuneError.invalid }
            try JSONEncoder().encode(manifest).write(to: directory.appendingPathComponent("manifest.json"), options: .atomic)
            return manifest
        } catch { try? fm.removeItem(at: directory); throw error }
    }
}
