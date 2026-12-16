// Draws the WortBar app icon (a stylised open book) and writes Resources/AppIcon.icns.
// Run:  swift Tools/make_icon.swift
import AppKit

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: size / 1024, y: size / 1024)

    // Background tile (macOS icon grid: 824pt tile, centred, soft shadow)
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    ctx.addPath(tilePath); ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(tilePath); ctx.clip()
    let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(red: 0.16, green: 0.30, blue: 0.62, alpha: 1).cgColor,
        NSColor(red: 0.07, green: 0.13, blue: 0.33, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    ctx.restoreGState()

    // One page as a path; `dir` = -1 for the left page, +1 for the right page.
    func page(_ dir: CGFloat, inset: CGFloat = 0, drop: CGFloat = 0) -> CGPath {
        let p = CGMutablePath()
        let spineTop = CGPoint(x: 512, y: 690 - drop), spineBottom = CGPoint(x: 512, y: 318 - drop)
        let outerTop = CGPoint(x: 512 + dir * (300 - inset), y: 730 - drop)
        let outerBottom = CGPoint(x: 512 + dir * (300 - inset), y: 370 - drop)
        p.move(to: spineBottom)
        p.addLine(to: spineTop)
        p.addCurve(to: outerTop, control1: CGPoint(x: 512 + dir * 90, y: 760 - drop), control2: CGPoint(x: 512 + dir * 200, y: 765 - drop))
        p.addLine(to: outerBottom)
        p.addCurve(to: spineBottom, control1: CGPoint(x: 512 + dir * 200, y: 405 - drop), control2: CGPoint(x: 512 + dir * 90, y: 400 - drop))
        p.closeSubpath()
        return p
    }

    // Cover peeking out below the pages
    for dir: CGFloat in [-1, 1] {
        ctx.addPath(page(dir, inset: -18, drop: 26))
        ctx.setFillColor(NSColor(red: 0.85, green: 0.20, blue: 0.18, alpha: 1).cgColor)
        ctx.fillPath()
    }
    // Page stack (thickness)
    for dir: CGFloat in [-1, 1] {
        ctx.addPath(page(dir, drop: 12))
        ctx.setFillColor(NSColor(red: 0.86, green: 0.84, blue: 0.78, alpha: 1).cgColor)
        ctx.fillPath()
    }
    // Top pages with a soft gradient towards the spine
    for dir: CGFloat in [-1, 1] {
        ctx.saveGState()
        ctx.addPath(page(dir)); ctx.clip()
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
            NSColor(red: 0.84, green: 0.82, blue: 0.77, alpha: 1).cgColor,
            NSColor(red: 1.0, green: 0.99, blue: 0.96, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: CGPoint(x: 512, y: 500), end: CGPoint(x: 512 + dir * 150, y: 500), options: [.drawsAfterEndLocation])
        ctx.restoreGState()
    }
    // "Text" lines that follow the page curve
    ctx.setLineCap(.round)
    for dir: CGFloat in [-1, 1] {
        for i in 0..<5 {
            let y = 650 - CGFloat(i) * 58
            let line = CGMutablePath()
            // Text is left-aligned: the right page starts at the spine, the left page at its outer edge.
            let (from, to): (CGFloat, CGFloat) = dir > 0 ? (60, i == 4 ? 170 : 245) : (245, i == 4 ? 135 : 60)
            line.move(to: CGPoint(x: 512 + dir * from, y: y + (dir > 0 ? 18 : 34)))
            line.addQuadCurve(to: CGPoint(x: 512 + dir * to, y: y + (dir > 0 ? 34 : 18)),
                              control: CGPoint(x: 512 + dir * 150, y: y + 44))
            ctx.addPath(line)
            ctx.setStrokeColor(NSColor(red: 0.16, green: 0.30, blue: 0.62, alpha: 0.38).cgColor)
            ctx.setLineWidth(16)
            ctx.strokePath()
        }
    }
    // Gold ribbon bookmark hanging from the spine
    let ribbon = CGMutablePath()
    ribbon.move(to: CGPoint(x: 540, y: 330))
    ribbon.addLine(to: CGPoint(x: 588, y: 330))
    ribbon.addLine(to: CGPoint(x: 588, y: 190))
    ribbon.addLine(to: CGPoint(x: 564, y: 214))
    ribbon.addLine(to: CGPoint(x: 540, y: 190))
    ribbon.closeSubpath()
    ctx.addPath(ribbon)
    ctx.setFillColor(NSColor(red: 0.98, green: 0.76, blue: 0.18, alpha: 1).cgColor)
    ctx.fillPath()
    // Spine line
    ctx.move(to: CGPoint(x: 512, y: 322)); ctx.addLine(to: CGPoint(x: 512, y: 688))
    ctx.setStrokeColor(NSColor(white: 0.55, alpha: 0.6).cgColor); ctx.setLineWidth(5); ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try! drawIcon(size: CGFloat(base * scale)).representation(using: .png, properties: [:])!
            .write(to: iconset.appendingPathComponent(name))
    }
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try! p.run(); p.waitUntilExit()
print("Wrote Resources/AppIcon.icns")
