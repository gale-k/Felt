import SwiftUI

/// Shared reading width, paper surface and type hierarchy for the main destinations.
struct FeltPage<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 24, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing, content: content)
                .frame(maxWidth: 760)
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
        }
        .background(FeltTheme.canvas)
    }
}

struct FeltHeading: View {
    let title: String
    let subtitle: String
    var accent: Color = FeltTheme.identity

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(.largeTitle, design: .serif, weight: .semibold))
                .foregroundStyle(FeltTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(accent)
        }
    }
}

struct FeltCard<Content: View>: View {
    var background = FeltTheme.surface
    var padding: CGFloat = 18
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: .rect(cornerRadius: 22))
            .overlay {
                RoundedRectangle(cornerRadius: 22)
                    .strokeBorder(FeltTheme.rule.opacity(0.76), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct FeltEmpty: View {
    let title: String
    let description: String
    let symbol: String
    let accent: Color

    var body: some View {
        FeltCard {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(.title3, design: .serif, weight: .semibold))
                .foregroundStyle(FeltTheme.ink)
            Text(description)
                .font(.subheadline)
                .foregroundStyle(FeltTheme.mutedInk)
        }
        .accessibilityElement(children: .combine)
    }
}

struct FeltMark: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "heart")
                .imageScale(.small)
                .accessibilityHidden(true)
            Text("felt.")
                .font(.system(.title3, design: .serif, weight: .semibold))
        }
        .foregroundStyle(FeltTheme.identity)
        .accessibilityLabel("Felt")
    }
}

struct FeltSectionTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(.title2, design: .serif, weight: .semibold))
            .foregroundStyle(FeltTheme.ink)
            .accessibilityAddTraits(.isHeader)
    }
}
