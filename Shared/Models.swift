import Foundation

struct PrivacySettings: Codable, Equatable, Sendable {
    var sensitivity = 0.5
    var shake = true
    var rotation = true
    var inactivity = 30
    var haptics = true
    var hideOnWristDown = true
    var valid: Bool { sensitivity.isFinite && (0...1).contains(sensitivity) && (0...300).contains(inactivity) }
}
struct Document: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var ext: String
    var folder: UUID? = nil
    var pages: Int = 0
    var revision: Int64 = 0
    /// Optional so libraries and manifests written before this field existed still decode.
    var importedAt: Date? = nil
}
struct Folder: Codable, Identifiable, Equatable { var id = UUID(); var name: String }
struct Position: Codable, Equatable { var page = 0; var zoom = 1.0; var x = 0.0; var y = 0.0 }
struct Page: Codable, Equatable, Sendable {
    var width: Int; var height: Int
    static let tile = 512
    var columns: Int { (width + Self.tile - 1) / Self.tile }
    var rows: Int { (height + Self.tile - 1) / Self.tile }
    var valid: Bool { (1...2400).contains(width) && (1...3200).contains(height) }
    func tileName(_ page: Int, _ row: Int, _ col: Int) -> String { "\(page)-\(row)-\(col).jpg" }
}
struct Manifest: Codable, Equatable, Sendable {
    var document: Document; var pages: [Page]
    var valid: Bool { !pages.isEmpty && pages.count <= 200 && pages.allSatisfy(\.valid) && document.pages == pages.count && document.name.count <= 200 && document.revision > 0 }
    var filenames: [String] { pages.enumerated().flatMap { i,p in (0..<p.rows).flatMap { r in (0..<p.columns).map { p.tileName(i,r,$0) } } } }
}
enum NeptuneError: LocalizedError {
    case invalid, limit, unavailable, locked, transfer
    var errorDescription: String? { switch self { case .invalid: return "The file is invalid or unsupported."; case .limit: return "File exceeds Neptune's size or page limit."; case .unavailable: return "Apple Watch is not ready."; case .locked: return "Password-protected PDFs are not supported."; case .transfer: return "The Watch could not store this document." } }
}
struct GestureDetector {
    private var lastHit: Double = -100
    private var lastTrigger: Double = -100
    private var baseline: [Double]? = nil
    private var awaySince: Double? = nil
    mutating func sample(time: Double, acceleration: Double, speed: Double, gravity: [Double], settings: PrivacySettings) -> Bool {
        guard time - lastTrigger > 2, gravity.count == 3 else { return false }
        if baseline == nil { baseline = gravity }
        let threshold = 2.4 - settings.sensitivity * 1.2
        if settings.shake && acceleration > threshold && speed > 1.4 {
            if time - lastHit > 0.12 && time - lastHit < 0.65 { lastTrigger = time; return true }
            if time - lastHit > 0.12 { lastHit = time }
        }
        if settings.rotation, let base = baseline {
            let dot = zip(base, gravity).reduce(0.0) { $0 + $1.0 * $1.1 }
            if dot < (0.0 + settings.sensitivity * 0.35) {
                if awaySince == nil { awaySince = time }
                if let since = awaySince, time - since > 0.35 { lastTrigger = time; return true }
            } else { awaySince = nil }
        }
        return false
    }
}
