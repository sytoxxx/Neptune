import Foundation

struct Storage {
    let root: URL
    init() throws {
        root = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Neptune", isDirectory: true)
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
    func load<T: Decodable>(_ type: T.Type, _ name: String, fallback: T) -> T { (try? JSONDecoder().decode(type, from: Data(contentsOf: url(name)))) ?? fallback }
    func save<T: Encodable>(_ value: T, _ name: String) throws { let path = url(name); try JSONEncoder().encode(value).write(to: path, options: .atomic); try protect(path) }
}
