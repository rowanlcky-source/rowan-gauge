// Use the three bars from the footer as the Finder and Dock icon.
import AppKit
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
for side in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let px = side * scale
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: CGFloat(px) / 100, y: CGFloat(px) / 100)
    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ radius: CGFloat) {
      ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: radius, cornerHeight: radius, transform: nil))
      ctx.fillPath()
    }
    ctx.setFillColor(CGColor(srgbRed: 0.00, green: 0.55, blue: 0.35, alpha: 1))
    box(5, 5, 90, 90, 21)
    ctx.setFillColor(CGColor(srgbRed: 0.88, green: 1.00, blue: 0.93, alpha: 1))
    for (i, h) in [22, 46, 33].enumerated() { box(28 + i * 16, 27, 12, h, 4) }
    let image = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    let name = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
    try image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
  }
}
