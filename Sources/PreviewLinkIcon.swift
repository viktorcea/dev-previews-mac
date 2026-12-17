import SwiftUI

enum PreviewLinkIcon: View {
    case server, live(HostingProvider), copy

    var body: some View {
        Canvas { context, size in
            var context = context
            context.scaleBy(x: size.width / 24, y: size.height / 24)
            let stroke = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)

            switch self {
            case .server:
                let frame = CGRect(x: 2, y: 4, width: 20, height: 16)
                context.stroke(Path(roundedRect: frame, cornerRadius: 2), with: .foreground, style: stroke)
                let details = Path { path in
                    for x in [10.0, 14.0, 18.0] {
                        path.move(to: CGPoint(x: x, y: 16))
                        path.addLine(to: CGPoint(x: x, y: 8))
                    }
                    for y in [12.0, 16.0] {
                        path.move(to: CGPoint(x: 6, y: y))
                        path.addLine(to: CGPoint(x: 6.01, y: y))
                    }
                }
                context.stroke(details, with: .foreground, style: stroke)
            case .live(.vercel):
                let triangle = Path { path in
                    path.move(to: CGPoint(x: 12, y: 1.608))
                    path.addLine(to: CGPoint(x: 24, y: 22.392))
                    path.addLine(to: CGPoint(x: 0, y: 22.392))
                    path.closeSubpath()
                }
                context.fill(triangle, with: .foreground)
            case .live(.netlify):
                // Netlify mark simplified for the 15-point menu icon.
                let mark = Path { path in
                    for points: [CGPoint] in [
                        [.init(x: 9, y: 12), .init(x: 20.5, y: 8.2), .init(x: 24, y: 12), .init(x: 20.5, y: 15.8)],
                        [.init(x: 8, y: 10.9), .init(x: 8, y: 4), .init(x: 12, y: 0), .init(x: 15.5, y: 3.5)],
                        [.init(x: 8, y: 13.1), .init(x: 8, y: 20), .init(x: 12, y: 24), .init(x: 15.5, y: 20.5)],
                        [.init(x: 0, y: 12), .init(x: 3.5, y: 8.5), .init(x: 7, y: 12), .init(x: 3.5, y: 15.5)]
                    ] {
                        path.addLines(points)
                        path.closeSubpath()
                    }
                }
                context.fill(mark, with: .foreground)
            case .live(.other):
                var globe = Path(ellipseIn: CGRect(x: 2, y: 2, width: 20, height: 20))
                globe.addEllipse(in: CGRect(x: 8, y: 2, width: 8, height: 20))
                globe.move(to: CGPoint(x: 2, y: 12))
                globe.addLine(to: CGPoint(x: 22, y: 12))
                context.stroke(globe, with: .foreground, style: stroke)
            case .copy:
                let front = CGRect(x: 8, y: 8, width: 14, height: 14)
                context.stroke(Path(roundedRect: front, cornerRadius: 2), with: .foreground, style: stroke)
                let back = Path { path in
                    path.move(to: CGPoint(x: 4, y: 16))
                    path.addQuadCurve(to: CGPoint(x: 2, y: 14), control: CGPoint(x: 2, y: 16))
                    path.addLine(to: CGPoint(x: 2, y: 4))
                    path.addQuadCurve(to: CGPoint(x: 4, y: 2), control: CGPoint(x: 2, y: 2))
                    path.addLine(to: CGPoint(x: 14, y: 2))
                    path.addQuadCurve(to: CGPoint(x: 16, y: 4), control: CGPoint(x: 16, y: 2))
                }
                context.stroke(back, with: .foreground, style: stroke)
            }
        }
        .frame(width: 15, height: 15)
        .accessibilityHidden(true)
    }
}
