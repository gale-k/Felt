import SwiftUI

/// Stable names for Felt's monochrome symbols, stored alongside system names and emoji.
enum FeltTrackingSymbol: String, CaseIterable {
    case tongue = "felt.tongue"
    case tongueFace = "felt.face.tongue"
    case copperIUD = "felt.iud.copper"
    case hormonalIUD = "felt.iud.hormonal"

    var title: String {
        switch self {
        case .tongue: "Tongue"
        case .tongueFace: "Face with tongue"
        case .copperIUD: "Copper IUD"
        case .hormonalIUD: "Hormonal IUD"
        }
    }

    func matches(_ query: String) -> Bool {
        let terms: [String]
        switch self {
        case .tongue, .tongueFace: terms = [title, "sticking out tongue", "mouth", "lick", "👅", "😛"]
        case .copperIUD, .hormonalIUD: terms = [title, "IUD coil", "contraceptive coil", "birth control", "intrauterine device"]
        }
        return terms.contains { $0.localizedStandardContains(query) }
    }
}

struct FeltTrackingGlyph: View {
    @ScaledMetric(relativeTo: .body) private var size = 19.0
    let symbol: FeltTrackingSymbol

    var body: some View {
        FeltTrackingOutline(symbol: symbol)
            .stroke(style: StrokeStyle(lineWidth: size / 11, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

/// All paths use a 24-point drawing area and inherit the tint of the icon's container.
private struct FeltTrackingOutline: Shape {
    let symbol: FeltTrackingSymbol

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x / 24 - 0.5) * size, y: rect.midY + (y / 24 - 0.5) * size)
        }
        func bounds(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(origin: point(x, y), size: CGSize(width: w * size / 24, height: h * size / 24))
        }

        var path = Path()
        switch symbol {
        case .tongue, .tongueFace:
            if symbol == .tongueFace {
                // Leave room below the chin line for the tongue silhouette.
                path.addArc(center: point(12, 11), radius: 9 * size / 24,
                            startAngle: .degrees(132), endAngle: .degrees(48), clockwise: false)
                path.move(to: point(8.3, 9))
                path.addLine(to: point(8.3, 10))
                path.move(to: point(15.7, 9))
                path.addLine(to: point(15.7, 10))
                path.move(to: point(6.8, 13.4))
                path.addQuadCurve(to: point(17.2, 13.4), control: point(12, 16))
                path.move(to: point(9, 14.4))
                path.addLine(to: point(9, 18))
                path.addQuadCurve(to: point(15, 18), control: point(12, 23))
                path.addLine(to: point(15, 14.4))
                path.move(to: point(12, 15.2))
                path.addLine(to: point(12, 17.8))
            } else {
                path.move(to: point(5, 4))
                path.addQuadCurve(to: point(19, 4), control: point(12, 7))
                path.addLine(to: point(19, 13))
                path.addCurve(to: point(5, 13), control1: point(19, 24), control2: point(5, 24))
                path.closeSubpath()
                path.move(to: point(12, 6))
                path.addLine(to: point(12, 13))
            }
        case .copperIUD, .hormonalIUD:
            // The T-shaped frame, central sleeve and retrieval threads define the silhouette.
            path.move(to: point(4, 6))
            path.addQuadCurve(to: point(12, 4.8), control: point(7, 3))
            path.addQuadCurve(to: point(20, 6), control: point(17, 3))
            path.move(to: point(12, 4.8))
            path.addLine(to: point(12, 8))
            if symbol == .copperIUD {
                path.move(to: point(12, 8))
                path.addLine(to: point(12, 16))
                for y: CGFloat in [8, 10.7, 13.4] {
                    path.move(to: point(10.3, y + 0.6))
                    path.addLine(to: point(13.7, y))
                }
            } else {
                path.addRoundedRect(in: bounds(10.25, 8, 3.5, 8), cornerSize: CGSize(width: size / 24, height: size / 24))
            }
            path.move(to: point(12, 16))
            path.addQuadCurve(to: point(9, 21), control: point(12, 19.6))
            path.move(to: point(12, 16))
            path.addQuadCurve(to: point(15, 21), control: point(12, 19.6))
        }
        return path
    }
}
