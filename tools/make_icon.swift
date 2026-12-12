// Generates the 1024x1024 app icon: graphite background, cobalt rounded square, white EEG line.
// Usage: swift tools/make_icon.swift <output.png>
import AppKit
import CoreGraphics

let size = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func rgb(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}
ctx.setFillColor(rgb(0x0F1D2B))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
let card = CGRect(x: 172, y: 172, width: 680, height: 680)
ctx.addPath(CGPath(roundedRect: card, cornerWidth: 170, cornerHeight: 170, transform: nil))
ctx.setFillColor(rgb(0x1A5FA8))
ctx.fillPath()
// EEG line: flat → two spikes → flat (y grows upward in CG)
let pts: [(CGFloat, CGFloat)] = [(232, 512), (400, 512), (452, 700), (520, 300), (580, 640), (628, 470), (668, 512), (792, 512)]
ctx.setStrokeColor(rgb(0xF4F7F8))
ctx.setLineWidth(46)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
for p in pts.dropFirst() { ctx.addLine(to: CGPoint(x: p.0, y: p.1)) }
ctx.strokePath()
let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
