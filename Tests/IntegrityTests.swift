import XCTest
@testable import NeptuneCore

/// Transfer-integrity, validation, persistence-compatibility and privacy-state tests for the
/// portable core. Run with `swift test`.
final class IntegrityTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("neptune-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// A one-page, one-tile archive with a minimal JPEG-framed tile.
    private func makeArchive(tile: Data = Data([0xFF, 0xD8, 1, 2, 3, 0xFF, 0xD9])) throws -> (URL, Manifest) {
        let manifest = Manifest(document: Document(name: "Boarding pass", ext: "pdf", pages: 1, revision: 7), pages: [Page(width: 40, height: 60)])
        try tile.write(to: root.appendingPathComponent("0-0-0.jpg"))
        let file = root.appendingPathComponent("doc.neptune")
        try Archive.write(manifest, tiles: root, to: file)
        return (file, manifest)
    }

    // MARK: Transfer integrity

    func testFailedArchiveReplacementPreservesPublishedPackage() throws {
        let (file, manifest) = try makeArchive()
        let published = try Data(contentsOf: file)
        try FileManager.default.removeItem(at: root.appendingPathComponent("0-0-0.jpg"))
        XCTAssertThrowsError(try Archive.write(manifest, tiles: root, to: file))
        XCTAssertEqual(try Data(contentsOf: file), published)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path), [file.lastPathComponent])
    }

    func testArchiveRejectsFlippedByte() throws {
        let (file, _) = try makeArchive()
        var bytes = try Data(contentsOf: file)
        bytes[bytes.count - 6] ^= 0xFF  // inside the tile payload, so its CRC no longer matches
        let corrupt = root.appendingPathComponent("corrupt.neptune")
        try bytes.write(to: corrupt)
        let out = root.appendingPathComponent("corrupt-out")
        XCTAssertThrowsError(try Archive.unpack(corrupt, to: out))
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path), "A failed unpack must leave no partial directory")
    }

    func testArchiveRejectsTrailingData() throws {
        let (file, _) = try makeArchive()
        var bytes = try Data(contentsOf: file)
        bytes.append(0x00)
        let padded = root.appendingPathComponent("padded.neptune")
        try bytes.write(to: padded)
        XCTAssertThrowsError(try Archive.unpack(padded, to: root.appendingPathComponent("padded-out")))
    }

    func testArchiveRejectsNonJPEGTile() throws {
        let (file, _) = try makeArchive(tile: Data([0x89, 0x50, 0x4E, 0x47, 1, 2]))
        XCTAssertThrowsError(try Archive.unpack(file, to: root.appendingPathComponent("png-out")))
    }

    func testArchiveRejectsWrongMagic() throws {
        let (file, _) = try makeArchive()
        var bytes = try Data(contentsOf: file)
        bytes[0] = UInt8(ascii: "X")
        let bad = root.appendingPathComponent("magic.neptune")
        try bytes.write(to: bad)
        XCTAssertThrowsError(try Archive.unpack(bad, to: root.appendingPathComponent("magic-out")))
    }

    func testArchiveRoundTripPreservesManifestAndWritesIt() throws {
        let (file, manifest) = try makeArchive()
        let out = root.appendingPathComponent("ok-out")
        XCTAssertEqual(try Archive.unpack(file, to: out), manifest)
        let stored = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: out.appendingPathComponent("manifest.json")))
        XCTAssertEqual(stored, manifest)
    }

    func testArchiveRefusesToOverwriteExistingDirectory() throws {
        let (file, _) = try makeArchive()
        let out = root.appendingPathComponent("existing")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: false)
        XCTAssertThrowsError(try Archive.unpack(file, to: out))
    }

    // MARK: Validation

    func testManifestRequiresPositiveRevision() {
        let m = Manifest(document: Document(name: "x", ext: "pdf", pages: 1, revision: 0), pages: [Page(width: 10, height: 10)])
        XCTAssertFalse(m.valid)
    }

    func testManifestRejectsTooManyPages() {
        let pages = Array(repeating: Page(width: 10, height: 10), count: 201)
        let m = Manifest(document: Document(name: "x", ext: "pdf", pages: 201, revision: 1), pages: pages)
        XCTAssertFalse(m.valid)
    }

    func testManifestRejectsOversizedPage() {
        let m = Manifest(document: Document(name: "x", ext: "pdf", pages: 1, revision: 1), pages: [Page(width: 2401, height: 100)])
        XCTAssertFalse(m.valid)
    }

    func testManifestRejectsOverlongName() {
        let m = Manifest(document: Document(name: String(repeating: "a", count: 201), ext: "pdf", pages: 1, revision: 1), pages: [Page(width: 10, height: 10)])
        XCTAssertFalse(m.valid)
    }

    func testTileNamesCoverEveryTileInOrder() {
        let m = Manifest(document: Document(name: "x", ext: "pdf", pages: 2, revision: 1),
                         pages: [Page(width: 600, height: 512), Page(width: 100, height: 100)])
        XCTAssertEqual(m.filenames, ["0-0-0.jpg", "0-0-1.jpg", "1-0-0.jpg"])
    }

    func testSettingsRejectsOutOfRangeInactivity() {
        var s = PrivacySettings()
        s.inactivity = 301
        XCTAssertFalse(s.valid)
        s.inactivity = 0
        XCTAssertTrue(s.valid)
        s.sensitivity = .nan
        XCTAssertFalse(s.valid)
    }

    // MARK: Persistence compatibility

    func testDocumentDecodesWithoutImportedAt() throws {
        // Libraries written before `importedAt` existed must still load.
        let id = UUID()
        let json = #"{"id":"\#(id.uuidString)","name":"Old","ext":"pdf","pages":3,"revision":5}"#
        let d = try JSONDecoder().decode(Document.self, from: Data(json.utf8))
        XCTAssertEqual(d.id, id)
        XCTAssertNil(d.importedAt)
        XCTAssertEqual(d.pages, 3)
    }

    func testDocumentRoundTripsImportedAt() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let d = Document(name: "New", ext: "png", pages: 1, revision: 1, importedAt: date)
        let decoded = try JSONDecoder().decode(Document.self, from: JSONEncoder().encode(d))
        XCTAssertEqual(decoded, d)
    }

    // MARK: Privacy state transitions

    func testShakeIgnoredWhenDisabled() {
        var detector = GestureDetector()
        var s = PrivacySettings()
        s.shake = false; s.rotation = false
        XCTAssertFalse(detector.sample(time: 1, acceleration: 5, speed: 5, gravity: [0, 0, 1], settings: s))
        XCTAssertFalse(detector.sample(time: 1.3, acceleration: 5, speed: 5, gravity: [0, 0, 1], settings: s))
    }

    func testDetectorCoolsDownAfterTrigger() {
        var detector = GestureDetector()
        var s = PrivacySettings()
        s.rotation = false
        _ = detector.sample(time: 10, acceleration: 3, speed: 2, gravity: [0, 0, 1], settings: s)
        XCTAssertTrue(detector.sample(time: 10.3, acceleration: 3, speed: 2, gravity: [0, 0, 1], settings: s))
        // Within the 2 s cooldown nothing fires, even with a fresh pair of hits.
        XCTAssertFalse(detector.sample(time: 11.0, acceleration: 3, speed: 2, gravity: [0, 0, 1], settings: s))
        XCTAssertFalse(detector.sample(time: 11.3, acceleration: 3, speed: 2, gravity: [0, 0, 1], settings: s))
    }

    func testRotationResetsWhenWristReturns() {
        var detector = GestureDetector()
        let s = PrivacySettings()
        XCTAssertFalse(detector.sample(time: 0, acceleration: 0, speed: 0, gravity: [0, 0, 1], settings: s))
        XCTAssertFalse(detector.sample(time: 1, acceleration: 0, speed: 0, gravity: [0, 0, -1], settings: s))
        // Back to the original orientation before the dwell elapses: no trigger.
        XCTAssertFalse(detector.sample(time: 1.2, acceleration: 0, speed: 0, gravity: [0, 0, 1], settings: s))
        XCTAssertFalse(detector.sample(time: 1.5, acceleration: 0, speed: 0, gravity: [0, 0, -1], settings: s))
    }
}
