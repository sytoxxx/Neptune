#if canImport(ImageIO)
import Foundation
import ImageIO

struct TileRequest: Hashable {
    let url: URL
    let pixels: Int

    init(url: URL, displayPixels: CGFloat) {
        self.url = url
        // Bucket Crown steps to share images while always covering the physical display pixels.
        var bucket = 32
        while CGFloat(bucket) < displayPixels && bucket < Page.tile { bucket *= 2 }
        self.pixels = bucket
    }
}

actor TileCache {
    static let shared = TileCache()
    private let budget: Int

    init(budget: Int = 4 * 1024 * 1024) { self.budget = budget }
    private var images: [TileRequest: CGImage] = [:]
    private var order: [TileRequest] = []
    private var bytes = 0

    func image(for request: TileRequest) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        if let image = images[request] {
            order.removeAll { $0 == request }
            order.append(request)
            return image
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: request.pixels,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let source = CGImageSourceCreateWithURL(request.url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              !Task.isCancelled else { return nil }
        let cost = image.bytesPerRow * image.height
        guard cost <= budget else { return image }
        while bytes + cost > budget, let oldest = order.first {
            order.removeFirst()
            if let removed = images.removeValue(forKey: oldest) { bytes -= removed.bytesPerRow * removed.height }
        }
        images[request] = image
        order.append(request)
        bytes += cost
        return image
    }
}
#endif
