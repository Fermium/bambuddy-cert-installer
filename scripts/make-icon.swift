import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
let icnsOut = URL(fileURLWithPath: args.count > 1 ? args[1] : "Resources/AppIcon.icns")
let pngOut = args.count > 2 ? URL(fileURLWithPath: args[2]) : nil

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let ink = rgb(0x1D1E20)
let shieldColor = rgb(0xE9E6E1)

func squircle(_ r: CGRect, n: CGFloat = 5) -> CGPath {
    let p = CGMutablePath()
    let a = r.width / 2, b = r.height / 2, cx = r.midX, cy = r.midY
    let steps = 720
    for i in 0..<steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = cx + a * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n)
        let y = cy + b * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n)
        i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
    }
    p.closeSubpath()
    return p
}

func shield() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 512, y: 232))
    p.addCurve(to: CGPoint(x: 748, y: 304), control1: CGPoint(x: 590, y: 292), control2: CGPoint(x: 676, y: 312))
    p.addCurve(to: CGPoint(x: 512, y: 800), control1: CGPoint(x: 748, y: 560), control2: CGPoint(x: 670, y: 712))
    p.addCurve(to: CGPoint(x: 276, y: 304), control1: CGPoint(x: 354, y: 712), control2: CGPoint(x: 276, y: 560))
    p.addCurve(to: CGPoint(x: 512, y: 232), control1: CGPoint(x: 348, y: 312), control2: CGPoint(x: 434, y: 292))
    p.closeSubpath()
    return p
}

func draw(px: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = CGFloat(px) / 1024
    ctx.translateBy(x: 0, y: CGFloat(px))
    ctx.scaleBy(x: k, y: -k)

    let body = squircle(CGRect(x: 100, y: 100, width: 824, height: 824))
    ctx.addPath(body)
    ctx.setFillColor(ink)
    ctx.fillPath()

    ctx.addPath(shield())
    ctx.setFillColor(shieldColor)
    ctx.fillPath()

    let tick = CGMutablePath()
    tick.move(to: CGPoint(x: 416, y: 520))
    tick.addLine(to: CGPoint(x: 490, y: 594))
    tick.addLine(to: CGPoint(x: 616, y: 436))
    ctx.addPath(tick)
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(58)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()

    ctx.addPath(body)
    ctx.setStrokeColor(rgb(0xFFFFFF, 0x26 / 255.0))
    ctx.setLineWidth(4)
    ctx.strokePath()
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, _ url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
}

let fm = FileManager.default
let set = fm.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try fm.createDirectory(at: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try writePNG(draw(px: base), set.appendingPathComponent("icon_\(base)x\(base).png"))
    try writePNG(draw(px: base * 2), set.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try fm.createDirectory(at: icnsOut.deletingLastPathComponent(), withIntermediateDirectories: true)
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set.path, "-o", icnsOut.path]
try p.run()
p.waitUntilExit()
try? fm.removeItem(at: set)
guard p.terminationStatus == 0 else { fatalError("iconutil failed") }
if let pngOut {
    try fm.createDirectory(at: pngOut.deletingLastPathComponent(), withIntermediateDirectories: true)
    try writePNG(draw(px: 512), pngOut)
}
print(icnsOut.path)
