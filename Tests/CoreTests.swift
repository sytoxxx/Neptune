import XCTest
@testable import NeptuneCore

final class CoreTests:XCTestCase {
    func testTileGeometry(){let p=Page(width:1200,height:1800);XCTAssertEqual(p.columns,3);XCTAssertEqual(p.rows,4);XCTAssertFalse(Page(width:-1,height:12).valid)}
    func testSettingsValidation(){var s=PrivacySettings();XCTAssertTrue(s.valid);s.sensitivity=2;XCTAssertFalse(s.valid)}
    func testShakeRequiresTwoSeparatedHits(){var detector=GestureDetector();var s=PrivacySettings();s.rotation=false;XCTAssertFalse(detector.sample(time:10,acceleration:3,speed:2,gravity:[0,0,1],settings:s));XCTAssertFalse(detector.sample(time:10.05,acceleration:3,speed:2,gravity:[0,0,1],settings:s));XCTAssertTrue(detector.sample(time:10.3,acceleration:3,speed:2,gravity:[0,0,1],settings:s));XCTAssertFalse(detector.sample(time:10.5,acceleration:3,speed:2,gravity:[0,0,1],settings:s))}
    func testRotationRequiresDwell(){var d=GestureDetector();let s=PrivacySettings();XCTAssertFalse(d.sample(time:10,acceleration:0,speed:0,gravity:[0,0,1],settings:s));XCTAssertFalse(d.sample(time:11,acceleration:0,speed:0,gravity:[0,0,-1],settings:s));XCTAssertTrue(d.sample(time:11.5,acceleration:0,speed:0,gravity:[0,0,-1],settings:s))}
    func testArchiveRoundTripAndTruncation() throws {
        let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true);defer{try? FileManager.default.removeItem(at:root)}
        let page=Page(width:20,height:30),m=Manifest(document:Document(name:"Sample",ext:"pdf",pages:1,revision:1),pages:[page]);let tile=Data([255,216,1,2,255,217]);try tile.write(to:root.appendingPathComponent("0-0-0.jpg"));let file=root.appendingPathComponent("file");try Archive.write(m,tiles:root,to:file);let out=root.appendingPathComponent("out");XCTAssertEqual(try Archive.unpack(file,to:out),m);XCTAssertEqual(try Data(contentsOf:out.appendingPathComponent("0-0-0.jpg")),tile);let truncated=root.appendingPathComponent("bad");try Data(Data(contentsOf:file).dropLast()).write(to:truncated);let bad=root.appendingPathComponent("bad-out");XCTAssertThrowsError(try Archive.unpack(truncated,to:bad));XCTAssertFalse(FileManager.default.fileExists(atPath:bad.path))
    }
    func testCRC32KnownVector(){XCTAssertEqual(Archive.checksum(Data("123456789".utf8)),0xcbf43926)}
    func testInvalidManifest(){let m=Manifest(document:Document(name:"test",ext:"pdf",pages:2,revision:1),pages:[Page(width:20,height:30)]);XCTAssertFalse(m.valid)}
}
