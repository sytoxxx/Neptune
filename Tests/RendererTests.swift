import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import NeptuneCore

final class RendererTests: XCTestCase {
    // All pages have a red lower-left quadrant inside an offset crop box.
    private func fixture(rotations: [Int], cropBoxes: [String] = []) -> Data {
        let kids = rotations.indices.map { "\(3 + $0) 0 R" }.joined(separator: " ")
        var objects = ["<< /Type /Catalog /Pages 2 0 R >>",
                       "<< /Type /Pages /Kids [\(kids)] /Count \(rotations.count) >>"]
        let contents = rotations.count + 3
        for (i, rotation) in rotations.enumerated() {
            let box = cropBoxes.isEmpty ? "50 60 250 360" : cropBoxes[i % cropBoxes.count]
            objects.append("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 400] /CropBox [\(box)] /Rotate \(rotation) /Resources << >> /Contents \(contents) 0 R >>")
        }
        let drawing = "1 0 0 rg 50 60 100 150 re f"
        objects.append("<< /Length \(drawing.utf8.count) >>\nstream\n\(drawing)\nendstream")
        var data = Data("%PDF-1.4\n".utf8)
        var offsets = [Int]()
        for (index, object) in objects.enumerated() {
            offsets.append(data.count)
            data.append(contentsOf: "\(index + 1) 0 obj\n\(object)\nendobj\n".utf8)
        }
        let start = data.count
        let rows = offsets.map { String(format: "%010d 00000 n \n", $0) }.joined()
        data.append(contentsOf: "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n\(rows)trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\nstartxref\n\(start)\n%%EOF\n".utf8)
        return data
    }

    private func withDirectory(_ body: (URL) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: url) }
        try body(url)
    }

    func testRotatedCroppedPagesSurviveTilingAndArchiving() throws {
        try withDirectory { directory in
            let input = directory.appendingPathComponent("rotations.pdf")
            try fixture(rotations: [0,90,180,270]).write(to: input)
            let output = directory.appendingPathComponent("tiles.neptune")
            let document = Document(name: "Quadrants", ext: "pdf", revision: 1)
            _ = try Renderer.build(document: document, original: input, output: output)
            let tiles = directory.appendingPathComponent("unpacked")
            let manifest = try Archive.unpack(output, to: tiles)
            XCTAssertEqual(manifest.pages.map(\.width), [1600,1800,1600,1800])
            XCTAssertEqual(manifest.pages.map(\.height), [2400,1200,2400,1200])
            // Corner order: upper left, upper right, lower right, lower left.
            for (index, page) in manifest.pages.enumerated() {
                let corners = [(0,0),(0,page.columns-1),(page.rows-1,page.columns-1),(page.rows-1,0)]
                for (corner, (row,col)) in corners.enumerated() {
                    let url = tiles.appendingPathComponent(page.tileName(index,row,col))
                    let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL,nil))
                    let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source,0,nil))
                    var pixel = [UInt8](repeating: 0, count: 4)
                    try pixel.withUnsafeMutableBytes { bytes in
                        let ctx = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
                        ctx.draw(image, in: CGRect(x: 0,y: 0,width: 1,height: 1))
                    }
                    XCTAssertGreaterThan(pixel[0],220)
                    XCTAssertEqual(pixel[1] < 60, corner == [3,0,1,2][index], "page \(index), corner \(corner)")
                }
            }
        }
    }

    func testTwoHundredMixedSizePagesAtLimit() throws {
        try withDirectory { directory in
            let input = directory.appendingPathComponent("long.pdf")
            try fixture(rotations: Array(repeating: 0, count: 200),
                        cropBoxes: ["0 0 300 3", "0 0 4 400"]).write(to: input)
            let manifest = try Renderer.build(document: Document(name: "Long", ext: "pdf", revision: 1),
                                              original: input, output: directory.appendingPathComponent("long.neptune"))
            XCTAssertEqual(manifest.pages.count, 200)
            XCTAssertEqual(manifest.pages[0], Page(width: 1800, height: 18))
            XCTAssertEqual(manifest.pages[199], Page(width: 24, height: 2400))
        }
    }

    func testPNGAndJPEGRenderAndRenamedPayloadIsRejected() throws {
        try withDirectory { directory in
            let context = try XCTUnwrap(CGContext(data: nil, width: 32, height: 24, bitsPerComponent: 8,
                                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
            let image = try XCTUnwrap(context.makeImage())
            for type in [UTType.png, UTType.jpeg] {
                let ext = try XCTUnwrap(type.preferredFilenameExtension)
                let input = directory.appendingPathComponent("fixture." + ext)
                let writer = try XCTUnwrap(CGImageDestinationCreateWithURL(input as CFURL, type.identifier as CFString, 1, nil))
                CGImageDestinationAddImage(writer, image, nil)
                XCTAssertTrue(CGImageDestinationFinalize(writer))
                let package = directory.appendingPathComponent(ext + ".neptune")
                let document = Document(name: "Fixture", ext: ext, revision: 1)
                let manifest = try Renderer.build(document: document, original: input, output: package)
                XCTAssertEqual(manifest.pages, [Page(width: 1800, height: 1350)])
                let wrongExtension = ext == "png" ? "jpg" : "png"
                XCTAssertThrowsError(try Renderer.build(document: Document(name: "Wrong type", ext: wrongExtension, revision: 1),
                                                       original: input, output: directory.appendingPathComponent("wrong.neptune")))
            }
        }
    }

    func testMalformedAndOverLimitPDFsDoNotProducePackages() throws {
        try withDirectory { directory in
            let input = directory.appendingPathComponent("invalid.pdf")
            let output = directory.appendingPathComponent("invalid.neptune")
            for bytes in [Data("broken".utf8), fixture(rotations: Array(repeating: 0, count: 201))] {
                try bytes.write(to: input)
                XCTAssertThrowsError(try Renderer.build(document: Document(name: "Invalid", ext: "pdf", revision: 1), original: input, output: output))
                XCTAssertFalse(FileManager.default.fileExists(atPath: output.path))
            }
        }
    }
}
