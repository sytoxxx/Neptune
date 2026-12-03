// Renders the Neptune app icons (opaque 1024×1024 PNG) with Core Graphics.
// Usage: swift scripts/render_icon.swift
// Writes iOS/Assets.xcassets/AppIcon.appiconset/Icon.png and the Watch equivalent.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func render(planetRadius r: CGFloat, ringWidth: CGFloat, moon: Bool, to path: String) {
    let size = 1024
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let c = CGPoint(x: 512, y: 512)
    // Background: OLED black with one faint navy glow above center.
    ctx.setFillColor(color(0x02040B)); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    let glow = CGGradient(colorsSpace: space, colors: [color(0x10214D), color(0x02040B)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 600), startRadius: 0, endCenter: CGPoint(x: 512, y: 600), endRadius: 640, options: [])

    let ringRect = CGRect(x: -r * 1.62, y: -r * 0.47, width: r * 3.24, height: r * 0.94)
    func ring(alpha: CGFloat, hex: UInt32, frontOnly: Bool) {
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        ctx.rotate(by: 18 * .pi / 180)
        if frontOnly { ctx.clip(to: CGRect(x: -2000, y: -2000, width: 4000, height: 2000)) } // lower half
        ctx.setStrokeColor(color(hex, alpha)); ctx.setLineWidth(ringWidth); ctx.setLineCap(.round)
        ctx.strokeEllipse(in: ringRect)
        ctx.restoreGState()
    }
    ring(alpha: 0.55, hex: 0x8ABEFF, frontOnly: false)

    // Planet body.
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)); ctx.clip()
    let body = CGGradient(colorsSpace: space, colors: [color(0x8ABEFF), color(0x3B8CFF), color(0x2A3BB0), color(0x6B4FE0)] as CFArray, locations: [0, 0.38, 0.75, 1])!
    ctx.drawLinearGradient(body, start: CGPoint(x: c.x - r, y: c.y + r), end: CGPoint(x: c.x + r, y: c.y - r), options: [])
    let light = CGGradient(colorsSpace: space, colors: [color(0xFFFFFF, 0.34), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    let hl = CGPoint(x: c.x - r * 0.42, y: c.y + r * 0.5)
    ctx.drawRadialGradient(light, startCenter: hl, startRadius: 0, endCenter: hl, endRadius: r * 0.95, options: [])
    let shade = CGGradient(colorsSpace: space, colors: [color(0x000000, 0), color(0x000000, 0.42)] as CFArray, locations: [0.55, 1])!
    let sc = CGPoint(x: c.x - r * 0.3, y: c.y + r * 0.3)
    ctx.drawRadialGradient(shade, startCenter: sc, startRadius: 0, endCenter: sc, endRadius: r * 1.55, options: [])
    ctx.restoreGState()

    ring(alpha: 1, hex: 0xD6E6FF, frontOnly: true)

    if moon {
        let m = CGPoint(x: c.x + r * 1.18, y: c.y + r * 1.02), mr = r * 0.085
        let mg = CGGradient(colorsSpace: space, colors: [color(0xC9B8FF), color(0x8B6DFF)] as CFArray, locations: [0, 1])!
        ctx.saveGState(); ctx.addEllipse(in: CGRect(x: m.x - mr, y: m.y - mr, width: mr * 2, height: mr * 2)); ctx.clip()
        ctx.drawLinearGradient(mg, start: CGPoint(x: m.x - mr, y: m.y + mr), end: CGPoint(x: m.x + mr, y: m.y - mr), options: [])
        ctx.restoreGState()
    }

    let url = URL(fileURLWithPath: path)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(dest), "Could not write \(path)")
    print("Wrote \(path)")
}

render(planetRadius: 250, ringWidth: 20, moon: true, to: "iOS/Assets.xcassets/AppIcon.appiconset/Icon.png")
// watchOS masks icons to a circle: larger planet, no moon near the edge.
render(planetRadius: 270, ringWidth: 22, moon: false, to: "Watch/Assets.xcassets/AppIcon.appiconset/Icon.png")
