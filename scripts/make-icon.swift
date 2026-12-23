// Draws the app icon: a bronze K on flat slate, with dark and tinted
// versions. Run from the repo root: swift scripts/make-icon.swift
import AppKit

let folder = "Klayboard/Assets.xcassets/AppIcon.appiconset"

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func draw(_ name: String, background: UInt32, letter: UInt32) throws {
    let side = 1024
    let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(color(background))
    ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))

    // Clipping to the letter's height cuts the arms off level.
    ctx.translateBy(x: 0, y: CGFloat(side))
    ctx.scaleBy(x: 1, y: -1)
    ctx.clip(to: CGRect(x: 0, y: 252, width: 1024, height: 520))
    ctx.translateBy(x: -34, y: 0) // centres the letter
    ctx.setStrokeColor(color(letter))
    ctx.setLineWidth(112)
    for (from, to) in [((368, 200), (368, 820)), ((368, 600), (736, 192)), ((500, 440), (752, 832))] {
        ctx.move(to: CGPoint(x: from.0, y: from.1))
        ctx.addLine(to: CGPoint(x: to.0, y: to.1))
        ctx.strokePath()
    }
    let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: "\(folder)/\(name).png"))
}

try draw("Klayboard_logo", background: 0x3A424E, letter: 0xD9A370)
try draw("Klayboard_logo_dark", background: 0x1C1F24, letter: 0xD9A370)
try draw("Klayboard_logo_tinted", background: 0x000000, letter: 0xE6E6E6)
