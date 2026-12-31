// macOS Finder draws the app and the Applications alias. Render only the backdrop.
import AppKit

let width = 620, height = 348
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
func color(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

func render(scale: Int) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let c = CGContext(data: nil, width: width * scale, height: height * scale, bitsPerComponent: 8,
                      bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.translateBy(x: 0, y: CGFloat(height * scale))
    c.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
        CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops)!
    }

    let ground = [0xffffff, 0xfafafc, 0xe3e4ea]
    c.drawLinearGradient(gradient(ground.map { color($0) }, [0, 0.45, 1]),
                         start: .zero, end: CGPoint(x: 0, y: 300), options: .drawsAfterEndLocation)
    // Off-center arcs with a narrow highlight along the machined edge.
    func arc(center: CGPoint, radius: CGFloat, opacity: CGFloat) {
        let tones = [0xf5f5f7, 0xe9e9ee, 0xc7cad0, 0xffffff, 0xffffff, 0xd6d9df]
        let colors = [color(tones[0], 0)] + tones.dropFirst().map { color($0, opacity) }
        let ramp = gradient(colors, [0, 0.30, 0.47, 0.50, 0.516, 1])
        c.drawRadialGradient(ramp, startCenter: center, startRadius: radius - 86,
                             endCenter: center, endRadius: radius + 86, options: .drawsAfterEndLocation)
    }
    arc(center: CGPoint(x: 424, y: -208), radius: 514, opacity: 0.50)
    arc(center: CGPoint(x: 248, y: -221), radius: 536, opacity: 0.85)

    // SF Symbols matches Finder's arrow weight and system proportions.
    let config = NSImage.SymbolConfiguration(pointSize: 34, weight: .medium)
    let symbol = NSImage(systemSymbolName: "arrow.right", accessibilityDescription: nil)!
        .withSymbolConfiguration(config)!
    let rect = CGRect(x: 310 - symbol.size.width / 2, y: 126 - symbol.size.height / 2,
                      width: symbol.size.width, height: symbol.size.height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    symbol.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    c.setBlendMode(.sourceIn)
    c.setFillColor(color(0x86868b))
    c.fill(rect)
    c.endTransparencyLayer()
    NSGraphicsContext.restoreGraphicsState()
    return c.makeImage()!
}

for scale in [1, 2] {
    let image = NSBitmapImageRep(cgImage: render(scale: scale))
    let url = folder.appendingPathComponent(scale == 1 ? "background.png" : "background@2x.png")
    try image.representation(using: .png, properties: [:])!.write(to: url)
}
