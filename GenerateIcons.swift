import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
enum GenerateIcons {
    static func main() throws {
        let iconSet = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let resources = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
        try FileManager.default.createDirectory(at: iconSet, withIntermediateDirectories: true)

        for size in [16, 32, 128, 256, 512] {
            try writePNG(to: iconSet.appendingPathComponent("icon_\(size)x\(size).png"), size: size, draw: drawAppIcon)
            try writePNG(to: iconSet.appendingPathComponent("icon_\(size)x\(size)@2x.png"), size: size * 2, draw: drawAppIcon)
        }
        for (name, connected) in [("PowerAMenuIdle", false), ("PowerAMenuFixed", true)] {
            try writePNG(to: resources.appendingPathComponent("\(name).png"), size: 72) { context in
                context.translateBy(x: -15, y: -17)
                context.scaleBy(x: 1.3, y: 1.3)
                drawController(in: context, template: true, lightOn: connected)
            }
        }
    }

    private static func writePNG(to url: URL, size: Int, draw: (CGContext) -> Void) throws {
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let scale = CGFloat(size) / 100
        context.scaleBy(x: scale, y: scale)
        draw(context)

        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }

    private static func drawAppIcon(in context: CGContext) {
        let tile = CGPath(roundedRect: CGRect(x: 6, y: 6, width: 88, height: 88),
                          cornerWidth: 22, cornerHeight: 22, transform: nil)
        context.saveGState()
        context.addPath(tile)
        context.clip()
        let colors = [
            CGColor(red: 0.09, green: 0.08, blue: 0.20, alpha: 1),
            CGColor(red: 0.29, green: 0.22, blue: 0.50, alpha: 1),
        ]
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: nil) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 100, y: 100), options: [])
        }
        context.setStrokeColor(CGColor(red: 0.79, green: 0.72, blue: 1, alpha: 0.34))
        context.setLineWidth(1.6)
        context.addPath(tile)
        context.strokePath()
        context.restoreGState()

        drawController(in: context, template: false, lightOn: true)
    }

    private static func drawController(in context: CGContext, template: Bool, lightOn: Bool) {
        let ink = template ? CGColor(gray: 0, alpha: 1) : CGColor(red: 0.87, green: 0.83, blue: 1, alpha: 1)
        let lime = template ? ink : CGColor(red: 0.78, green: 0.98, blue: 0.44, alpha: 1)
        let shell = CGMutablePath()
        shell.move(to: CGPoint(x: 33, y: 66))
        shell.addCurve(to: CGPoint(x: 18, y: 42), control1: CGPoint(x: 24, y: 67), control2: CGPoint(x: 20, y: 55))
        shell.addCurve(to: CGPoint(x: 34, y: 34), control1: CGPoint(x: 15, y: 28), control2: CGPoint(x: 24, y: 23))
        shell.addLine(to: CGPoint(x: 42, y: 42))
        shell.addQuadCurve(to: CGPoint(x: 47, y: 44), control: CGPoint(x: 44, y: 44))
        shell.addLine(to: CGPoint(x: 53, y: 44))
        shell.addQuadCurve(to: CGPoint(x: 58, y: 42), control: CGPoint(x: 56, y: 44))
        shell.addLine(to: CGPoint(x: 66, y: 34))
        shell.addCurve(to: CGPoint(x: 82, y: 42), control1: CGPoint(x: 76, y: 23), control2: CGPoint(x: 85, y: 28))
        shell.addCurve(to: CGPoint(x: 67, y: 66), control1: CGPoint(x: 80, y: 55), control2: CGPoint(x: 76, y: 67))
        shell.addQuadCurve(to: CGPoint(x: 57, y: 63), control: CGPoint(x: 62, y: 66))
        shell.addLine(to: CGPoint(x: 43, y: 63))
        shell.addQuadCurve(to: CGPoint(x: 33, y: 66), control: CGPoint(x: 38, y: 66))
        shell.closeSubpath()

        if !template {
            context.setFillColor(CGColor(red: 0.13, green: 0.11, blue: 0.29, alpha: 1))
            context.addPath(shell)
            context.fillPath()
        }
        context.setStrokeColor(ink)
        context.setLineWidth(template ? 5.4 : 4.4)
        context.setLineJoin(.round)
        context.addPath(shell)
        context.strokePath()

        context.setLineWidth(4.2)
        context.setLineCap(.round)
        context.move(to: CGPoint(x: 29, y: 49))
        context.addLine(to: CGPoint(x: 41, y: 49))
        context.move(to: CGPoint(x: 35, y: 43))
        context.addLine(to: CGPoint(x: 35, y: 55))
        context.strokePath()
        context.setFillColor(lime)
        context.fillEllipse(in: CGRect(x: 59, y: 44, width: 11, height: 11))

        let light = CGRect(x: 45.5, y: 73, width: 9, height: 9)
        if lightOn {
            context.fillEllipse(in: light)
        } else {
            context.setLineWidth(3.3)
            context.strokeEllipse(in: light.insetBy(dx: 1, dy: 1))
        }
    }
}
