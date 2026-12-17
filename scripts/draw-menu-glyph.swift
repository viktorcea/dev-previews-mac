import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 2 else {
    fatalError("Usage: swift scripts/draw-menu-glyph.swift Artwork/MenuGlyph.pdf")
}

var bounds = CGRect(x: 0, y: 0, width: 18, height: 18)
let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let pdf = CGContext(url as CFURL, mediaBox: &bounds, nil) else {
    fatalError("Could not create the menu glyph PDF.")
}

pdf.beginPDFPage(nil)
pdf.setStrokeColor(gray: 0, alpha: 1)
pdf.setLineWidth(1.65)
pdf.setLineCap(.round)
pdf.setLineJoin(.round)

pdf.move(to: CGPoint(x: 6.1, y: 12.1))
pdf.addLine(to: CGPoint(x: 6.1, y: 15.1))
pdf.addLine(to: CGPoint(x: 9.35, y: 15.1))
pdf.addCurve(to: CGPoint(x: 16.2, y: 9),
             control1: CGPoint(x: 13.2, y: 15.1),
             control2: CGPoint(x: 16.2, y: 12.5))
pdf.addCurve(to: CGPoint(x: 9.35, y: 2.9),
             control1: CGPoint(x: 16.2, y: 5.5),
             control2: CGPoint(x: 13.2, y: 2.9))
pdf.addLine(to: CGPoint(x: 6.1, y: 2.9))
pdf.addLine(to: CGPoint(x: 6.1, y: 5.9))
pdf.strokePath()

pdf.move(to: CGPoint(x: 1.8, y: 9))
pdf.addLine(to: CGPoint(x: 11.3, y: 9))
pdf.move(to: CGPoint(x: 8.55, y: 11.65))
pdf.addLine(to: CGPoint(x: 11.3, y: 9))
pdf.addLine(to: CGPoint(x: 8.55, y: 6.35))
pdf.strokePath()

pdf.endPDFPage()
pdf.closePDF()
