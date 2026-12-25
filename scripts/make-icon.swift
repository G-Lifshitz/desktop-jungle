// Turns design/icon.png into the app icon and the repo's preview picture.
// Run through make-icon.sh, which says where to put them.
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let art = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: "design/icon.png")))!.cgImage!
// The smallest sizes only have room for the folder.
let close = art.cropping(to: CGRect(x: 118, y: 150, width: 790, height: 790))!
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func canvas(_ w: Int, _ h: Int) -> CGContext {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    return c
}
func color(_ v: UInt32, _ a: Double = 1) -> CGColor { CGColor(srgbRed: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, alpha: a) }
func fade(_ c: CGContext, _ top: CGColor, _ bottom: CGColor, _ r: CGRect) {
    c.drawLinearGradient(CGGradient(colorsSpace: sRGB, colors: [top, bottom] as CFArray, locations: [0, 1])!, start: CGPoint(x: r.midX, y: r.maxY), end: CGPoint(x: r.midX, y: r.minY), options: [])
}
func save(_ c: CGContext, _ name: String) throws {
    try NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name))
}

func tile(_ c: CGContext, _ r: CGRect, small: Bool = false) {
    let shape = CGPath(roundedRect: r, cornerWidth: r.width * 0.226, cornerHeight: r.width * 0.226, transform: nil), unit = c.ctm.a * r.width / 824
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12 * unit), blur: 24 * unit, color: color(0x081408, 0.35))
    c.addPath(shape); c.setFillColor(color(0x12302E)); c.fillPath()
    c.restoreGState()
    c.saveGState(); c.addPath(shape); c.clip(); c.draw(small ? close : art, in: r); c.restoreGState()
    guard !small else { return }
    // Light along the edge.
    c.saveGState(); c.addPath(shape); c.setLineWidth(r.width / 137); c.replacePathWithStrokedPath(); c.clip()
    fade(c, color(0xFFFFFF, 0.35), color(0xFFFFFF, 0.04), r)
    c.restoreGState()
}

func icon(_ px: Int) -> CGContext {
    let c = canvas(px, px), small = px <= 64, inset = small ? 64.0 : 100   // Apple's grid: an 824 tile centred on 1024
    c.scaleBy(x: Double(px) / 1024, y: Double(px) / 1024)
    tile(c, CGRect(x: inset, y: inset, width: 1024 - inset * 2, height: 1024 - inset * 2), small: small)
    return c
}

for s in [16, 32, 128, 256, 512] {
    try save(icon(s), "icon_\(s)x\(s).png")
    try save(icon(s * 2), "icon_\(s)x\(s)@2x.png")
}

// GitHub wants 1280 x 640.
let c = canvas(1280, 640)
fade(c, color(0x2C6660), color(0x0D211F), CGRect(x: 0, y: 0, width: 1280, height: 640))
tile(c, CGRect(x: 730, y: 90, width: 460, height: 460))
func text(_ s: String, _ size: Double, _ weight: NSFont.Weight, _ ink: CGColor, x: Double, y: Double) {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    c.textPosition = CGPoint(x: x, y: y)
    CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: font, NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink])), c)
}
text("Kudzu", 172, .heavy, color(0xFFFFFF), x: 80, y: 300)
text("The files you ignore get overgrown.", 34, .medium, color(0xC9E8DC), x: 88, y: 226)
try save(c, "social-preview.png")
