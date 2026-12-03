#if canImport(ImageIO)
import XCTest
import ImageIO
@testable import NeptuneCore

final class TileCacheTests: XCTestCase {
    func testPhysicalResolutionBucketsAndSourceLimit() {
        let url = URL(fileURLWithPath: "/synthetic")
        XCTAssertEqual(TileRequest(url: url, displayPixels: 34.1).pixels, 64)
        XCTAssertEqual(TileRequest(url: url, displayPixels: 128).pixels, 128)
        XCTAssertEqual(TileRequest(url: url, displayPixels: 129).pixels, 256)
        XCTAssertEqual(TileRequest(url: url, displayPixels: 1000).pixels, Page.tile)
    }

    func testDownsamplePreservesAspectAndEvictsLeastRecentlyUsed() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let context = try XCTUnwrap(CGContext(data: nil, width: 512, height: 256, bitsPerComponent: 8,
                                              bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let original = try XCTUnwrap(context.makeImage())
        let source = dir.appendingPathComponent("source.jpg")
        let writer = try XCTUnwrap(CGImageDestinationCreateWithURL(source as CFURL, "public.jpeg" as CFString, 1, nil))
        CGImageDestinationAddImage(writer, original, nil)
        XCTAssertTrue(CGImageDestinationFinalize(writer))
        let request = TileRequest(url: source, displayPixels: 64)
        let probe = await TileCache().image(for: request)
        let decoded = try XCTUnwrap(probe)
        XCTAssertEqual(decoded.width, 64)
        XCTAssertEqual(decoded.height, 32)
        let cache = TileCache(budget: decoded.bytesPerRow * decoded.height)
        let other = dir.appendingPathComponent("other.jpg")
        try FileManager.default.copyItem(at: source, to: other)
        let first = await cache.image(for: request)
        XCTAssertNotNil(first)
        try FileManager.default.removeItem(at: source)
        let hit = await cache.image(for: request)
        XCTAssertTrue(first === hit)
        let second = await cache.image(for: TileRequest(url: other, displayPixels: 64))
        XCTAssertNotNil(second)
        let evicted = await cache.image(for: request)
        XCTAssertNil(evicted)
    }
}
#endif
