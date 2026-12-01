import SwiftUI

#if os(iOS)
import UIKit
#endif

struct TrackingOption: Identifiable {
    let id: UUID
    let name: String
    let icon: String
    let colorHex: String
    let fallback: String
}

/// The same collection drives the composer, full library, search and style preview.
struct SelectableTrackingItems: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let options: [TrackingOption]
    let selectedIDs: Set<UUID>
    let style: SelectionStyle
    let identifierPrefix: String
    var labelPrefix: String? = nil
    var dense = false
    var onToggle: (UUID) -> Void

    var body: some View {
        switch style {
        case .pills:
            WrappingSelectionLayout {
                ForEach(options) { choice($0, hasLongLabels: false) }
            }
        case .tiles, .circles:
            let hasLongLabels = options.contains { $0.name.count > 18 }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: columnWidth(hasLongLabels: hasLongLabels)), spacing: 8)],
                      alignment: .leading, spacing: 8) {
                ForEach(options) { choice($0, hasLongLabels: hasLongLabels) }
            }
        }
    }

    // Wider columns fit full wellbeing names while keeping a bounded height
    // proposal during the transition from the locked view to the grid.
    private func columnWidth(hasLongLabels: Bool) -> CGFloat {
        if typeSize.isAccessibilitySize { return 138 }
        if hasLongLabels { return 83 }
        if style == .circles { return 74 }
        return dense ? 66 : 83
    }

    private func choice(_ option: TrackingOption, hasLongLabels: Bool) -> some View {
        TrackingChoice(option: option, style: style, selected: selectedIDs.contains(option.id),
                       dense: dense, hasLongLabels: hasLongLabels) {
            onToggle(option.id)
        }
        .accessibilityLabel(labelPrefix.map { "\($0) \(option.name)" } ?? option.name)
        .accessibilityIdentifier("\(identifierPrefix).\(option.id.uuidString)")
    }
}

private struct TrackingChoice: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var iconSize = 22.0

    let option: TrackingOption
    let style: SelectionStyle
    let selected: Bool
    let dense: Bool
    let hasLongLabels: Bool
    let toggle: () -> Void

    var body: some View {
        Button {
            #if os(iOS)
            UISelectionFeedbackGenerator().selectionChanged()
            #endif
            toggle()
        } label: {
            switch style {
            case .pills: pill
            case .tiles: tile
            case .circles: circleTile
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(FeltTheme.ink)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: selected)
    }

    /// A single circular icon and its label keep each group visually open.
    private var circleTile: some View {
        VStack(spacing: 6) {
            glyph(size: iconSize)
                .frame(width: max(46, iconSize + 14), height: max(46, iconSize + 14))
                .background(accent.opacity(selected ? fillOpacity + 0.20 : 0.16), in: .circle)
                .overlay {
                    if selected { Circle().strokeBorder(ink.opacity(0.75), lineWidth: 1) }
                }
                .overlay(alignment: .topTrailing) {
                    if selected {
                        checkmark.padding(4).background(FeltTheme.surface, in: .circle)
                    }
                }
            tileLabel
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .top)
        .contentShape(.interaction, Rectangle())
    }

    private var pill: some View {
        HStack(spacing: 7) {
            glyph(size: iconSize * 0.76)
            Text(option.name)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
            checkmark.opacity(selected ? 1 : 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .frame(minHeight: 44)
        .background(accent.opacity(selected ? fillOpacity : 0.07), in: .capsule)
        .background(FeltTheme.canvas, in: .capsule)
        .overlay { Capsule().strokeBorder(selected ? ink.opacity(0.65) : FeltTheme.rule, lineWidth: 1) }
        .contentShape(.interaction, Capsule())
    }

    private var tile: some View {
        VStack(spacing: dense ? 4 : 7) {
            ZStack(alignment: .topTrailing) {
                glyph(size: iconSize)
                    .frame(width: max(40, iconSize + 14), height: max(40, iconSize + 14))
                    .background(accent.opacity(selected ? fillOpacity + 0.12 : 0.14), in: .circle)
                    .frame(maxWidth: .infinity)
                if selected {
                    checkmark
                        .padding(3)
                        .frame(minWidth: 17, minHeight: 17)
                        .background(FeltTheme.surface, in: .circle)
                }
            }
            tileLabel
                .font(.caption.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, dense ? 4 : 8)
        .frame(maxWidth: .infinity, minHeight: dense ? 69 : 83)
        .background(accent.opacity(selected ? fillOpacity : 0.04), in: .rect(cornerRadius: 15))
        .background(FeltTheme.canvas, in: .rect(cornerRadius: 15))
        .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(selected ? ink.opacity(0.65) : (dense ? Color.clear : FeltTheme.rule), lineWidth: 1) }
        .contentShape(.interaction, RoundedRectangle(cornerRadius: 15))
    }

    @ViewBuilder
    private var tileLabel: some View {
        if typeSize.isAccessibilitySize {
            Text(option.name)
        } else {
            Text(option.name).lineLimit(hasLongLabels ? 3 : 2, reservesSpace: dense)
        }
    }

    private func glyph(size: Double) -> some View {
        TrackingIcon(value: option.icon, fallback: option.fallback)
            .font(.system(size: size, weight: .medium))
            .foregroundStyle(ink)
            .frame(width: size + 2, height: size + 2)
    }

    private var checkmark: some View {
        Image(systemName: "checkmark")
            .font(.caption2.weight(.bold))
            .foregroundStyle(ink)
            .accessibilityHidden(true)
    }

    private var accent: Color { FeltTheme.color(option.colorHex) }
    private var fillOpacity: Double { colorScheme == .dark ? 0.27 : 0.28 }

    // Tint the foreground towards ink so even very light or dark custom colours
    // keep the glyph readable on both the muted and the selected surfaces.
    private var ink: Color { FeltTheme.trackingInk(option.colorHex, onDark: colorScheme == .dark) }
}
