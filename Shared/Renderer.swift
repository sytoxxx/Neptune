#if !os(watchOS)
import Foundation
import UniformTypeIdentifiers
import CoreGraphics
import ImageIO

enum Renderer {
    /// Maps the page's crop box, with its /Rotate applied, onto `rect`, scaling up or down.
    /// (`CGPDFPage.getDrawingTransform` never scales up, so it left pages at ~1/3 size.)
    static func fit(_ page: CGPDFPage, into rect: CGRect, _ ctx: CGContext) {
        let box = page.getBoxRect(.cropBox)
        let angle = ((Int(page.rotationAngle) % 360) + 360) % 360
        let w = angle % 180 == 90 ? box.height : box.width
        let h = angle % 180 == 90 ? box.width : box.height
        ctx.scaleBy(x: rect.width / w, y: rect.height / h)
        switch angle {
        case 90: ctx.translateBy(x: 0, y: box.width); ctx.rotate(by: -.pi / 2)
        case 180: ctx.translateBy(x: box.width, y: box.height); ctx.rotate(by: .pi)
        case 270: ctx.translateBy(x: box.height, y: 0); ctx.rotate(by: .pi / 2)
        default: break
        }
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ctx.clip(to: box)
    }

    static func build(document: Document, original: URL, output: URL) throws -> Manifest {
        let fm = FileManager.default
        let dir = output.deletingLastPathComponent().appendingPathComponent("render-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        var doc = document
        var pages = [Page]()
        var tileBytes: Int64 = 0
        func render(_ size: CGSize, index: Int, draw: (CGContext, CGRect) -> Void) throws {
            guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { throw NeptuneError.invalid }
            let scale = min(1800 / size.width, 2400 / size.height)
            guard scale.isFinite else { throw NeptuneError.invalid }
            let p = Page(width: max(1, Int(size.width * scale)), height: max(1, Int(size.height * scale)))
            pages.append(p)
            let full = CGRect(x: 0, y: 0, width: p.width, height: p.height)
            for row in 0..<p.rows { for col in 0..<p.columns {
                try autoreleasepool {
                    let x = col * Page.tile, y = row * Page.tile
                    let w = min(Page.tile, p.width-x), h = min(Page.tile, p.height-y)
                    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw NeptuneError.invalid }
                    ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0,y: 0,width: w,height: h))
                    ctx.translateBy(x: -CGFloat(x), y: -CGFloat(p.height-y-h)); draw(ctx,full)
                    let tileURL = dir.appendingPathComponent(p.tileName(index,row,col))
                    guard let cg = ctx.makeImage(),
                          let destination = CGImageDestinationCreateWithURL(tileURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
                    else { throw NeptuneError.invalid }
                    CGImageDestinationAddImage(destination, cg, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
                    guard CGImageDestinationFinalize(destination) else { throw NeptuneError.invalid }
                    tileBytes += Int64(try tileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) + 8
                    guard tileBytes <= Archive.maxBytes else { throw NeptuneError.limit }
                }
            } }
        }
        if doc.ext == "pdf" {
            guard let pdf = CGPDFDocument(original as CFURL) else { throw NeptuneError.invalid }
            guard !pdf.isEncrypted else { throw NeptuneError.locked }
            guard (1...200).contains(pdf.numberOfPages) else { throw NeptuneError.limit }
            for i in 1...pdf.numberOfPages {
                guard let page = pdf.page(at:i) else { throw NeptuneError.invalid }
                var size = page.getBoxRect(.cropBox).size
                if abs(page.rotationAngle) % 180 == 90 { size = CGSize(width:size.height,height:size.width) }
                try render(size,index:i-1) { ctx, rect in fit(page, into: rect, ctx); ctx.drawPDFPage(page) }
            }
        } else {
            let options = [kCGImageSourceShouldCache: false] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(original as CFURL, options),
                  let identifier = CGImageSourceGetType(source),
                  let type = UTType(identifier as String),
                  let expected = UTType(filenameExtension: doc.ext),
                  type.conforms(to: expected),
                  let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceCreateThumbnailWithTransform: true,
                      kCGImageSourceThumbnailMaxPixelSize: 2400
                  ] as CFDictionary),
                  CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
            else { throw NeptuneError.invalid }
            try render(CGSize(width:cg.width,height:cg.height),index:0) { ctx, rect in ctx.interpolationQuality = .high; ctx.draw(cg,in:rect) }
        }
        doc.pages = pages.count
        let manifest = Manifest(document:doc,pages:pages)
        try Archive.write(manifest, tiles:dir,to:output)
        return manifest
    }
}
#endif
