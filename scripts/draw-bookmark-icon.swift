import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 3 else {
    fatalError("Usage: swift draw-bookmark-icon.swift MenuGlyph.pdf BookmarkIcon.png")
}

let source = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = URL(fileURLWithPath: CommandLine.arguments[2])
guard let document = CGPDFDocument(source as CFURL), let page = document.page(at: 1) else {
    fatalError("Could not read the existing menu glyph.")
}

let size = 360
let bounds = CGRect(x: 0, y: 0, width: size, height: size)
let artwork = bounds.insetBy(dx: 12, dy: 12)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let alpha = CGImageAlphaInfo.premultipliedLast.rawValue
guard let glyph = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: 0, space: colorSpace, bitmapInfo: alpha),
      let icon = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                           bytesPerRow: 0, space: colorSpace,
                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
    fatalError("Could not allocate a bitmap for the bookmark icon.")
}

let mediaBox = page.getBoxRect(.mediaBox)
let scale = min(artwork.width / mediaBox.width, artwork.height / mediaBox.height)
let transform = CGAffineTransform(a: scale, b: 0, c: 0, d: scale,
                                  tx: artwork.midX - mediaBox.midX * scale,
                                  ty: artwork.midY - mediaBox.midY * scale)
glyph.saveGState()
glyph.concatenate(transform)
glyph.drawPDFPage(page)
glyph.restoreGState()
glyph.setBlendMode(.sourceIn)
glyph.setFillColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1)
glyph.fill(bounds)

guard let mark = glyph.makeImage() else { fatalError("Could not render the menu glyph.") }
icon.setFillColor(red: 0.10, green: 0.15, blue: 0.21, alpha: 1)
icon.fill(bounds)
icon.draw(mark, in: bounds)
icon.saveGState()
icon.concatenate(transform)
icon.setFillColor(red: 0.43, green: 0.87, blue: 0.58, alpha: 1)
icon.fillEllipse(in: CGRect(x: 1.25, y: 13, width: 3.5, height: 3.5))
icon.restoreGState()

guard let image = icon.makeImage(),
      let png = CGImageDestinationCreateWithURL(destination as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("Could not create the bookmark PNG.")
}
CGImageDestinationAddImage(png, image, nil)
guard CGImageDestinationFinalize(png) else { fatalError("Could not write the bookmark PNG.") }
