#!/usr/bin/env swift
//
// Draws the Repper app icon and writes it as a PNG.
//
//   swift scripts/render_icon.swift <style> <size> <inset> <out.png>
//
// Styles are `AppIcon`, `AppIcon-Dark` and `AppIcon-Tinted`. The icon is generated
// rather than kept as a binary blob so the geometry below stays the source of truth
// and any size can be re-cut without a drawing program.
//
// The mark is two repetitions in the velocity domain: a lobe above the zero line
// (concentric, the load going up), one below (eccentric), one above. That is exactly
// what `positiveLobes` in Shared/Signal.swift counts, so the icon is a picture of the
// thing the app does rather than a generic waveform.
//
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Authoring grid. Every number below is in these units and scales to any output size.
let grid: CGFloat = 300

/// Half the stroke is the governing constraint. Where the curve turns, the radius of
/// curvature of the centre line is `R = 1.5 * d^2 / A` for a cubic with a horizontal
/// handle of length `d` spanning a vertical distance `A`. The inner edge of the stroke
/// has radius `R - lineWidth / 2`, and once that approaches zero the turn renders as a
/// spike instead of a curve. The geometry below holds `R = 24` against a half-width of
/// 8, so the inner edge still has radius 16 — twice the stroke — and reads as round.
let lineWidth: CGFloat = 16

struct Style {
    let background: CGColor
    let wave: CGColor
}

func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: 1)
}

/// `AppIcon-Tinted` is deliberately greyscale: iOS maps its luminance onto whatever
/// tint the wearer picked, so the wave has to be the brightest thing in the frame.
let styles: [String: Style] = [
    "AppIcon": Style(background: srgb(0, 0, 0),
                     wave: srgb(0x30 / 255, 0xD1 / 255, 0x58 / 255)),
    "AppIcon-Dark": Style(background: srgb(0, 0, 0),
                          wave: srgb(0x30 / 255, 0xD1 / 255, 0x58 / 255)),
    "AppIcon-Tinted": Style(background: srgb(0, 0, 0),
                            wave: srgb(1, 1, 1)),
]

/// Zero line at y = 161, crests 66 above it, the trough 44 below: the lobe that lifts
/// the weight is shorter and taller than the one that lowers it, which is what the
/// recordings show. Quarter spans are 84 wide with 42-unit handles, which is what buys
/// the curvature margin described above.
func wavePath() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 16, y: 161))
    p.addCurve(to: CGPoint(x: 66, y: 95),
               control1: CGPoint(x: 24, y: 161), control2: CGPoint(x: 24, y: 95))
    p.addCurve(to: CGPoint(x: 150, y: 205),
               control1: CGPoint(x: 108, y: 95), control2: CGPoint(x: 108, y: 205))
    p.addCurve(to: CGPoint(x: 234, y: 95),
               control1: CGPoint(x: 192, y: 205), control2: CGPoint(x: 192, y: 95))
    p.addCurve(to: CGPoint(x: 284, y: 161),
               control1: CGPoint(x: 276, y: 95), control2: CGPoint(x: 276, y: 161))
    return p
}

/// `inset` shrinks the drawing about the centre. The phone icon is masked to a rounded
/// square and uses 0.90; the watch icon is masked to a circle and needs 0.80, or the
/// ends of the wave sit on the rim.
func render(style: Style, size: Int, inset: CGFloat, to url: URL) throws {
    // No alpha channel: App Store validation rejects app icons that carry one.
    guard let ctx = CGContext(data: nil, width: size, height: size,
                              bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw NSError(domain: "icon", code: 1) }

    ctx.setFillColor(style.background)
    ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

    // The grid runs top-down like a drawing program, so the context is flipped once
    // here rather than every y being written upside down above.
    let scale = CGFloat(size) / grid
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: scale, y: -scale)
    ctx.translateBy(x: grid / 2, y: grid / 2)
    ctx.scaleBy(x: inset, y: inset)
    ctx.translateBy(x: -grid / 2, y: -grid / 2)

    ctx.setLineCap(.round)
    ctx.setStrokeColor(style.wave)
    ctx.setLineWidth(lineWidth)
    ctx.addPath(wavePath())
    ctx.strokePath()

    guard let image = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(url as CFURL,
                                                     UTType.png.identifier as CFString,
                                                     1, nil)
    else { throw NSError(domain: "icon", code: 2) }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "icon", code: 3) }
}

let args = CommandLine.arguments
guard args.count >= 5, let style = styles[args[1]],
      let size = Int(args[2]), let inset = Double(args[3])
else {
    FileHandle.standardError.write(
        "usage: render_icon.swift <AppIcon|AppIcon-Dark|AppIcon-Tinted> <size> <inset> <out.png>\n"
            .data(using: .utf8)!)
    exit(2)
}
try render(style: style, size: size, inset: CGFloat(inset),
           to: URL(fileURLWithPath: args[4]))
