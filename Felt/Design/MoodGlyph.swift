import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

enum MoodIconStyle: String, CaseIterable, Identifiable {
    case expressive, line, emoji
    var id: Self { self }

    var name: String {
        switch self {
        case .expressive: "Expressive"
        case .line: "Line"
        case .emoji: "Emoji"
        }
    }
}

/// Draws the five original expressions at any size. Callers give the mood its accessible name.
struct MoodGlyph: View {
    let score: Int
    let colorHex: String
    var icon: String = ""
    var size: CGFloat = 42
    @AppStorage("felt.moodStyle") private var style: MoodIconStyle = .expressive

    var body: some View {
        Group {
            if !icon.isEmpty, UIImageSymbol.isAvailable(icon) {
                Circle().fill(wash).overlay {
                    Image(systemName: icon)
                        .font(.system(size: size * 0.46, weight: .semibold))
                        .foregroundStyle(FeltTheme.ink)
                }
            } else if !icon.isEmpty || style == .emoji {
                Circle().fill(wash).overlay {
                    Text(icon.isEmpty ? emoji : icon)
                        .font(.system(size: size * 0.52))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            } else {
                Circle()
                    .fill(style == .line ? .clear : wash)
                    .overlay {
                        if style == .line {
                            Circle().strokeBorder(FeltTheme.ink.opacity(0.45), lineWidth: 1.2)
                        }
                    }
                    .overlay {
                        MoodExpression(score: score)
                            .stroke(
                                style == .line ? FeltTheme.ink : Color(red: 0.18, green: 0.15, blue: 0.20),
                                style: StrokeStyle(lineWidth: max(1.35, size * 0.046), lineCap: .round, lineJoin: .round)
                            )
                    }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var wash: Color { FeltTheme.color(colorHex).opacity(0.85) }

    private var emoji: String {
        switch score {
        case 5: "😄"
        case 4: "🙂"
        case 3: "😐"
        case 2: "🙁"
        default: "😣"
        }
    }
}

private struct MoodExpression: Shape {
    var score: Int

    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        for x in [CGFloat(0.35), 0.65] {
            if score == 5 {
                path.move(to: point(x - 0.07, 0.42))
                path.addQuadCurve(to: point(x + 0.07, 0.42), control: point(x, 0.27))
            } else if score <= 1 {
                path.move(to: point(x - 0.055, 0.37))
                path.addLine(to: point(x, 0.41))
                path.addLine(to: point(x + 0.055, 0.37))
            } else {
                path.move(to: point(x, 0.40))
                path.addLine(to: point(x, 0.416))
            }
        }

        path.move(to: point(0.34, score < 3 ? 0.66 : 0.56))
        switch score {
        case 5:
            path.addLine(to: point(0.66, 0.56))
            path.addQuadCurve(to: point(0.34, 0.56), control: point(0.50, 0.91))
        case 4:
            path.addQuadCurve(to: point(0.66, 0.56), control: point(0.50, 0.77))
        case 3:
            path.addLine(to: point(0.66, 0.56))
        case 2:
            path.addQuadCurve(to: point(0.66, 0.66), control: point(0.50, 0.49))
        default:
            path.addQuadCurve(to: point(0.50, 0.52), control: point(0.41, 0.52))
            path.addQuadCurve(to: point(0.66, 0.66), control: point(0.59, 0.52))
        }
        return path
    }
}

// A custom definition may use a system symbol or an emoji instead of its category's face.
private enum UIImageSymbol {
    static func isAvailable(_ name: String) -> Bool {
        #if os(macOS)
        NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        #else
        UIImage(systemName: name) != nil
        #endif
    }
}
