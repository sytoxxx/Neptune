import Foundation
import XCTest
@testable import NeptuneCore

final class StorageTests: XCTestCase {
    private var directory: URL!
    private var storage: Storage!
    private let metadataName = "library.json"

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        storage = try Storage(root: directory)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testLaunchCleanupPreservesOriginalsAndRecoveryFiles() throws {
        let id = UUID().uuidString
        let discarded = ["render-\(id)", "stage-\(id)", "archive-\(id).tmp"]
        let preserved = ["\(id).pdf", "library.json.backup", "stage-\(id).pdf", "stage-not-a-uuid"]
        for name in discarded + preserved { try Data().write(to: storage.url(name)) }
        storage.removeAbandonedWork()
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        XCTAssertEqual(Set(names), Set(preserved))
    }

    func testFreshInstallAndLegacyMetadata() throws {
        XCTAssertEqual(try storage.load([Int].self, metadataName, fallback: []).state, [])
        try Data("[1]".utf8).write(to: storage.url(metadataName))
        XCTAssertEqual(try storage.load([Int].self, metadataName, fallback: []).state, [1])
    }

    func testCorruptionWithoutBackupBlocksLoadAndSave() throws {
        let damaged = Data("[1,".utf8)
        try damaged.write(to: storage.url(metadataName))
        XCTAssertThrowsError(try storage.load([Int].self, metadataName, fallback: []))
        XCTAssertThrowsError(try storage.save([Int](), metadataName))
        XCTAssertEqual(try Data(contentsOf: storage.url(metadataName)), damaged)
    }

    func testBackupRecoveryPreservesDamagedFile() throws {
        try storage.save([1], metadataName)
        try storage.save([1, 2], metadataName)
        let damaged = Data("[[[".utf8)
        try damaged.write(to: storage.url(metadataName))
        let recovered = try storage.load([Int].self, metadataName, fallback: [])
        XCTAssertTrue(recovered.recovered)
        XCTAssertEqual(recovered.state, [1])
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let original = try XCTUnwrap(files.first { $0.pathExtension == "unreadable" })
        XCTAssertEqual(try Data(contentsOf: original), damaged)
        XCTAssertFalse(try storage.load([Int].self, metadataName, fallback: []).recovered)
        try storage.save([3], metadataName)
    }

    func testRecoveryDoesNotResurrectDeletedDocumentAfterCheckpoint() throws {
        let deleted = Document(name: "Deleted", ext: "pdf")
        let remaining = Document(name: "Remaining", ext: "png")
        try storage.save([deleted, remaining], metadataName)
        try storage.save([remaining], metadataName)
        try storage.checkpoint([remaining], metadataName)
        try Data("damaged primary".utf8).write(to: storage.url(metadataName))
        XCTAssertEqual(try storage.load([Document].self, metadataName, fallback: []).state, [remaining])
    }

    func testInterruptedFirstWriteRecoversFromCompletedBackup() throws {
        try Data("[3]".utf8).write(to: storage.url(metadataName + ".backup"))
        XCTAssertThrowsError(try storage.save([Int](), metadataName))
        XCTAssertEqual(try storage.load([Int].self, metadataName, fallback: []).state, [3])
    }

    func testFailedBackupRotationLeavesCommittedMetadataIntact() throws {
        try Data("[1]".utf8).write(to: storage.url(metadataName))
        try FileManager.default.createDirectory(at: storage.url(metadataName + ".backup"), withIntermediateDirectories: false)
        XCTAssertThrowsError(try storage.save([2], metadataName))
        XCTAssertEqual(try storage.load([Int].self, metadataName, fallback: []).state, [1])
    }
}
