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

/// Reordering belongs to one Log group, even when the same item also appears elsewhere.
struct TrackingChoiceReordering {
    let move: (UUID, UUID) -> Bool
}

/// The same collection drives the composer, full library, search and style preview.
struct SelectableTrackingItems: View {
    private struct HeldTile {
        let id: UUID
        let origin: CGPoint
        var moved = false
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var tileSpace
    @State private var frames: [UUID: CGRect] = [:]
    @State private var held: HeldTile?
    @State private var target: UUID?
    @State private var menu: UUID?
    let options: [TrackingOption]
    let selectedIDs: Set<UUID>
    let style: SelectionStyle
    let identifierPrefix: String
    var labelPrefix: String? = nil
    var dense = false
    var onEdit: ((UUID) -> Void)?
    var reordering: TrackingChoiceReordering?
    var onToggle: (UUID) -> Void

    @ViewBuilder
    var body: some View {
        if reordering != nil {
            #if os(iOS)
            layout.coordinateSpace(name: tileSpace)
                .background {
                    LogTilePressHost(canBegin: { tile(at: $0) != nil }, handle: handlePress)
                }
            #else
            layout.coordinateSpace(name: tileSpace)
                .highPriorityGesture(DragGesture(minimumDistance: 8, coordinateSpace: .named(tileSpace))
                    .onChanged { value in
                        if held == nil { begin(at: value.startLocation) }
                        update(at: value.location)
                    }
                    .onEnded { value in finish(at: value.location, showMenu: false) })
            #endif
        } else {
            layout
        }
    }

    @ViewBuilder
    private var layout: some View {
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

    @ViewBuilder
    private func choice(_ option: TrackingOption, hasLongLabels: Bool) -> some View {
        let choice = TrackingChoice(option: option, style: style, selected: selectedIDs.contains(option.id),
                       dense: dense, hasLongLabels: hasLongLabels) {
            onToggle(option.id)
        }
        .accessibilityLabel(labelPrefix.map { "\($0) \(option.name)" } ?? option.name)
        .accessibilityIdentifier("\(identifierPrefix).\(option.id.uuidString)")
        .accessibilityActions { itemActions(option) }

        // Only expanded, unfiltered Log items get measured as reorder targets.
        if reordering != nil {
            let measured = choice
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(tileSpace)) } action: { frame in
                    frames[option.id] = frame
                }
                .onDisappear { frames.removeValue(forKey: option.id) }
                .opacity(held?.id == option.id && held?.moved == true ? 0.55 : 1)
                .overlay {
                    if target == option.id {
                        RoundedRectangle(cornerRadius: 12).strokeBorder(FeltTheme.identity, lineWidth: 2)
                            .allowsHitTesting(false)
                    }
                }
            #if os(iOS)
            measured.confirmationDialog(option.name, isPresented: menuBinding(for: option.id), titleVisibility: .visible) {
                itemActions(option)
            }
            #else
            measured.contextMenu { itemActions(option) }
            #endif
        } else {
            choice.contextMenu { itemActions(option) }
        }
    }

    private func tile(at point: CGPoint) -> UUID? {
        options.first { frames[$0.id]?.contains(point) == true }?.id
    }

    private func begin(at point: CGPoint) {
        if let id = tile(at: point) { held = HeldTile(id: id, origin: point) }
    }

    private func update(at point: CGPoint) {
        guard let held else { return }
        if !held.moved && hypot(point.x - held.origin.x, point.y - held.origin.y) > 8 {
            self.held?.moved = true
        }
        let destination = self.held?.moved == true ? tile(at: point) : nil
        let target = destination == held.id ? nil : destination
        if target != self.target { self.target = target }
    }

    private func finish(at point: CGPoint, showMenu: Bool) {
        update(at: point)
        if let held {
            if held.moved, let target {
                _ = reordering?.move(held.id, target)
            } else if !held.moved, showMenu {
                menu = held.id
            }
        }
        held = nil
        target = nil
    }

    #if os(iOS)
    private func menuBinding(for id: UUID) -> Binding<Bool> {
        Binding(get: { menu == id }, set: { if !$0 && menu == id { menu = nil } })
    }

    private func handlePress(_ state: UIGestureRecognizer.State, point: CGPoint) {
        switch state {
        case .began: begin(at: point)
        case .changed: update(at: point)
        case .ended: finish(at: point, showMenu: true)
        case .cancelled, .failed:
            held = nil
            target = nil
        default: break
        }
    }
    #endif

    @ViewBuilder
    private func itemActions(_ option: TrackingOption) -> some View {
        if let onEdit {
            Button("Edit \(option.name)", systemImage: "pencil") { onEdit(option.id) }
                .accessibilityIdentifier("composer.editItem.\(option.id.uuidString)")
        }
        if let reordering, let index = options.firstIndex(where: { $0.id == option.id }) {
            // Offer an equivalent reorder to people who use VoiceOver or the context menu.
            if index > options.startIndex {
                Button("Move earlier", systemImage: "arrow.up") { _ = reordering.move(option.id, options[index - 1].id) }
            }
            if index + 1 < options.endIndex {
                Button("Move later", systemImage: "arrow.down") { _ = reordering.move(option.id, options[index + 1].id) }
            }
        }
    }
}

#if os(iOS)
/// Resolve a scroll, a tap, and a held tile at the scroll view that owns those touches.
private struct LogTilePressHost: UIViewRepresentable {
    let canBegin: (CGPoint) -> Bool
    let handle: (UIGestureRecognizer.State, CGPoint) -> Void

    func makeUIView(context: Context) -> Host {
        let host = Host()
        host.isUserInteractionEnabled = false
        return host
    }

    func updateUIView(_ host: Host, context: Context) {
        host.canBegin = canBegin
        host.handle = handle
    }

    static func dismantleUIView(_ host: Host, coordinator: ()) { host.detach() }

    final class Press: UILongPressGestureRecognizer {}

    final class Host: UIView, UIGestureRecognizerDelegate {
        var canBegin: ((CGPoint) -> Bool)?
        var handle: ((UIGestureRecognizer.State, CGPoint) -> Void)?
        private lazy var press: Press = {
            let press = Press(target: self, action: #selector(receive(_:)))
            press.minimumPressDuration = 0.4
            press.delegate = self
            return press
        }()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            detach()
            guard window != nil else { return }
            var ancestor = superview
            while let view = ancestor, !(view is UIScrollView) { ancestor = view.superview }
            ancestor?.addGestureRecognizer(press)
        }

        func detach() { press.view?.removeGestureRecognizer(press) }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            canBegin?(touch.location(in: self)) == true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            // A quick swipe can scroll immediately. Once a hold has won, it owns the release.
            !(other is UIPanGestureRecognizer) && !(other is Press)
        }

        @objc private func receive(_ recognizer: UILongPressGestureRecognizer) {
            handle?(recognizer.state, recognizer.location(in: self))
        }
    }
}
#endif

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
