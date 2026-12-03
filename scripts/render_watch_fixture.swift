import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Writes synthetic, already-tiled pages into a new staging directory.
// The output is useful for simulator UI testing and contains no transport messages.
guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift scripts/render_watch_fixture.swift <new directory>\n".utf8))
    exit(2)
}
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let files = FileManager.default
guard !files.fileExists(atPath: root.path) else {
    FileHandle.standardError.write(Data("Choose a directory that does not exist.\n".utf8))
    exit(2)
}
let id = "4F60D5A2-BB2C-4505-9895-54C2D3C07968"
let tiles = root.appendingPathComponent("\(id)-1.tiles", isDirectory: true)
try files.createDirectory(at: tiles, withIntermediateDirectories: true)
let document: [String: Any] = ["id": id, "name": "Field Notes", "ext": "pdf", "pages": 2, "revision": 1]
let dimensions = ["width": 1024, "height": 1024]

for (index, title) in ["Coastal Survey", "Observation Log"].enumerated() {
    guard let graphics = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8,
                                   bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: graphics, flipped: false)
    let navy = NSColor(srgbRed: 0.04, green: 0.10, blue: 0.19, alpha: 1)
    let blue = NSColor(srgbRed: 0.06, green: 0.39, blue: 0.59, alpha: 1)
    func fill(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ color: NSColor) {
        color.setFill()
        NSBezierPath(rect: NSRect(x: x, y: 1024 - y - height, width: width, height: height)).fill()
    }
    func label(_ value: String, x: Int, y: Int, size: CGFloat, color: NSColor, bold: Bool = false) {
        let font = NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
        (value as NSString).draw(at: CGPoint(x: CGFloat(x), y: 1024 - CGFloat(y) - size * 1.2),
                                 withAttributes: [.font: font, .foregroundColor: color])
    }
    fill(0, 0, 1024, 1024, NSColor(srgbRed: 0.96, green: 0.96, blue: 0.93, alpha: 1))
    fill(0, 0, 1024, 245, navy)
    label("NEPTUNE / FIELD NOTES", x: 55, y: 45, size: 37, color: .systemTeal, bold: true)
    label(title, x: 55, y: 105, size: 78, color: .white, bold: true)
    label("SECTION 0\(index + 1) / SYNTHETIC SAMPLE", x: 55, y: 300, size: 31, color: blue, bold: true)
    let observations = ["West buoy", "Clear", "Stable tide", "12:30 UTC"]
    for (row, field) in ["Survey point", "Visibility", "Observation", "Next check"].enumerated() {
        let y = 410 + 123 * row
        fill(55, y - 25, 916, 3, .lightGray)
        label(field, x: 55, y: y, size: 38, color: navy, bold: true)
        label(observations[(index + row) % observations.count], x: 420, y: y, size: 34, color: navy)
    }
    label("FIELD TEST CARD / PAGE \(index + 1) OF 2", x: 55, y: 928, size: 31, color: blue)
    NSGraphicsContext.restoreGraphicsState()

    guard let page = graphics.makeImage() else { exit(1) }
    for row in 0..<2 {
        for column in 0..<2 {
            let frame = CGRect(x: column * 512, y: row * 512, width: 512, height: 512)
            let url = tiles.appendingPathComponent("\(index)-\(row)-\(column).jpg")
            guard let image = page.cropping(to: frame),
                  let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { exit(1) }
            CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
            guard CGImageDestinationFinalize(destination) else { exit(1) }
        }
    }
}

func writeJSON(_ value: [String: Any], to url: URL) throws {
    try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]).write(to: url, options: .atomic)
}
try writeJSON(["document": document, "pages": [dimensions, dimensions]], to: tiles.appendingPathComponent("manifest.json"))
let settings: [String: Any] = ["sensitivity": 0.5, "shake": true, "rotation": true,
                               "inactivity": 0, "haptics": true, "hideOnWristDown": true]
try writeJSON(["documents": [document], "positions": [:], "tombstones": [:], "settings": settings],
              to: root.appendingPathComponent("watch.json"))
