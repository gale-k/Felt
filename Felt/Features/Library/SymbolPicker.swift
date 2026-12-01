import SwiftUI
import UniformTypeIdentifiers

/// A curated grid covers the starter catalogue and common alternatives. An exact
/// system name can also be previewed even when it isn't in a curated section.
struct SymbolPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var selection: String

    @State private var term = ""
    @State private var emojiMode = false
    @State private var emoji = ""
    @State private var importing = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Picker("Icon type", selection: $emojiMode) {
                        Text("SF Symbols").tag(false)
                        Text("Emoji").tag(true)
                    }
                    .pickerStyle(.segmented)
                    if emojiMode { emojiOptions } else { symbols }
                }
                .padding(18)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(FeltTheme.canvas)
            .navigationTitle("Choose an icon")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Import Image", systemImage: "photo") { importing = true }
                        Button("Use Default", systemImage: "arrow.uturn.backward") { choose("") }
                    } label: {
                        Label("Icon options", systemImage: "ellipsis.circle")
                    }
                }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            do {
                choose(try TrackingIcon.importImage(from: result.get()))
            } catch {
                importError = "Felt couldn’t open that image."
            }
        }
        .alert("Couldn’t import the icon", isPresented: Binding(
            get: { importError != nil }, set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
        #if os(macOS)
        .frame(minWidth: 470, minHeight: 480)
        #endif
    }

    private var symbols: some View {
        let search = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = Self.catalogue.map { category in
            (category.title, category.icons.filter {
                search.isEmpty || $0.localizedStandardContains(search)
                    || $0.replacingOccurrences(of: ".", with: " ").localizedStandardContains(search)
            })
        }
        let exact = TrackingIcon.hasSymbol(search) && !matches.contains { $0.1.contains(search) }
        return VStack(alignment: .leading, spacing: 17) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(FeltTheme.mutedInk)
                TextField("Search symbols", text: $term)
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier("tracking.symbol.search")
            }
            .padding(10)
            .background(FeltTheme.surface, in: .rect(cornerRadius: 10))
            if exact {
                iconGrid("Exact system symbol", icons: [search])
            }
            ForEach(matches.filter { !$0.1.isEmpty }, id: \.0) { title, icons in
                iconGrid(title, icons: icons)
            }
            if !exact && matches.allSatisfy({ $0.1.isEmpty }) {
                ContentUnavailableView.search(text: search)
            }
        }
    }

    private var emojiOptions: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                TextField("Enter an emoji", text: $emoji)
                    .textFieldStyle(.roundedBorder)
                Button("Use Emoji") { choose(emoji) }
                    .disabled(emoji.count != 1 || !TrackingIcon.isEmoji(emoji))
            }
            iconGrid("Emoji", icons: ["😊", "😌", "✨", "💛", "🌿", "🌧️", "📚", "☕️", "🎨", "🎧", "🏃", "😴"])
        }
    }

    private func iconGrid(_ title: String, icons: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 68 : 48), spacing: 8)], spacing: 8) {
                ForEach(icons, id: \.self) { icon in
                    Button { choose(icon) } label: {
                        TrackingIcon(value: icon)
                            .font(.title3)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(selection == icon ? FeltTheme.identityWash : FeltTheme.surface,
                                        in: .rect(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(FeltTheme.identity)
                    .accessibilityLabel(icon.replacingOccurrences(of: ".", with: " "))
                    .accessibilityAddTraits(selection == icon ? .isSelected : [])
                    .help(icon)
                }
            }
        }
    }

    private func choose(_ value: String) {
        selection = value
        dismiss()
    }

    private static let catalogue: [(title: String, icons: [String])] = {
        let starters = StarterDefinitions.all
        let choices: [(String, [String])] = [
            ("Feelings", starters.filter { $0.content.kind == .emotion }.map { $0.content.icon }),
            ("Activities", starters.filter { $0.content.kind == .activity }.map { $0.content.icon }),
            ("People, nature and objects", StarterDefinitions.groups.map { $0.content.icon }
             + ["person", "sun.max", "moon.stars", "heart", "star", "leaf", "snow", "umbrella",
                "drop.fill", "pawprint.fill", "pencil", "photo", "camera.fill", "mountain.2.fill",
                "wand.and.stars", "globe.europe.africa.fill", "ruler", "calendar", "graduationcap", "crown.fill"])
        ]
        return choices.map { title, icons in
            var seen: Set<String> = []
            return (title, icons.filter { seen.insert($0).inserted && TrackingIcon.hasSymbol($0) })
        }
    }()
}

/// Both group and item editors use the same preview and icon chooser.
struct TrackingIconField: View {
    @Binding var icon: String
    var fallback: String
    @State private var showingPicker = false

    var body: some View {
        Button { showingPicker = true } label: {
            LabeledContent("Icon") {
                HStack(spacing: 8) {
                    TrackingIcon(value: icon, fallback: fallback)
                        .font(.body)
                        .frame(width: 22, height: 22)
                        .foregroundStyle(FeltTheme.identity)
                    Text(TrackingIcon.label(for: icon))
                        .lineLimit(1)
                    Image(systemName: "chevron.forward")
                        .font(.caption)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingPicker) { SymbolPicker(selection: $icon) }
    }
}

struct TrackingColourField: View {
    @Binding var colour: String
    var fallback = ""

    var body: some View {
        HStack {
            TextField("Colour", text: $colour, prompt: Text("Hex, e.g. #A18AB6"))
            Circle()
                .fill(FeltTheme.color(colour.isEmpty ? fallback : colour))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
        }
    }

    static func normalised(_ value: String) -> String? {
        let raw = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { return "" }
        let digits = raw.starts(with: "#") ? String(raw.dropFirst()) : raw
        guard digits.count == 6, UInt32(digits, radix: 16) != nil else { return nil }
        return "#" + digits.uppercased()
    }
}
