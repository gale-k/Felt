import SwiftUI
import UniformTypeIdentifiers

/// Browse coordinated collections or search the entire symbol catalogue by name.
struct SymbolPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var selection: String

    @State private var term = ""
    @State private var emojiMode = false
    @State private var emoji = ""
    @State private var importing = false
    @State private var importError: String?
    @State private var catalogue: TrackingSymbolCatalogue?
    @State private var catalogueLoaded = false

    var body: some View {
        NavigationStack {
            pickerPage("Choose an icon") {
                Picker("Icon type", selection: $emojiMode) {
                    Text("SF Symbols").tag(false)
                    Text("Emoji").tag(true)
                }
                .pickerStyle(.segmented)
                if emojiMode {
                    emojiInput
                    collections
                } else {
                    symbolSearch
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .task {
            catalogue = await TrackingSymbolCatalogue.load.value
            catalogueLoaded = true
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

    private func pickerPage<Content: View>(
        _ title: String, @ViewBuilder content: () -> Content
    ) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18, content: content)
                .padding(18)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
        }
        .background(FeltTheme.canvas)
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        #endif
        .toolbar {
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

    private var symbolSearch: some View {
        let search = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(FeltTheme.mutedInk)
                    .accessibilityHidden(true)
                TextField("Search symbols", text: $term)
                    .textFieldStyle(.plain)
                    .accessibilityIdentifier("tracking.symbol.search")
                if !term.isEmpty {
                    Button {
                        term = ""
                    } label: {
                        Label("Clear search", systemImage: "xmark.circle.fill")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(FeltTheme.mutedInk)
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(FeltTheme.surface, in: .rect(cornerRadius: 10))
            if search.isEmpty {
                if let catalogue {
                    allSymbolsLink(catalogue)
                } else if !catalogueLoaded {
                    ProgressView("Loading symbol library")
                }
                collections
            } else {
                searchResults(for: search)
            }
        }
    }

    private func searchResults(for query: String) -> some View {
        let matches = TrackingIconCollection.available.compactMap { collection -> (title: String, icons: [String])? in
            let icons = collection.matchingSymbols(query)
            return icons.isEmpty ? nil : (collection.title, icons)
        }
        // An installed system symbol can be chosen even when it isn't curated.
        let exact = !matches.contains { $0.icons.contains(query) } && TrackingIcon.hasSymbol(query)
        let shown = Set(matches.flatMap(\.icons) + (exact ? [query] : []))
        let more = catalogue?.matches(query, excluding: shown) ?? []
        return LazyVStack(alignment: .leading, spacing: 18) {
            if exact {
                iconSection("Exact system symbol", icons: [query])
            }
            ForEach(matches, id: \.title) { title, icons in
                iconSection(title, icons: icons)
            }
            if !more.isEmpty {
                Text("More symbols").font(.headline).accessibilityAddTraits(.isHeader)
                catalogueGrid(more)
            } else if !catalogueLoaded {
                ProgressView("Loading symbol library")
            } else if !exact && matches.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }

    private func allSymbolsLink(_ catalogue: TrackingSymbolCatalogue) -> some View {
        NavigationLink {
            pickerPage("All Symbols") {
                LazyVGrid(columns: collectionColumns, spacing: 10) {
                    ForEach(catalogue.categories) { category in
                        NavigationLink {
                            pickerPage(category.title) {
                                catalogueGrid(catalogue.symbols(in: category))
                            }
                        } label: {
                            collectionCard(category.title, icons: [category.icon])
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(category.title)
                        .accessibilityIdentifier("tracking.icon.category.\(category.id)")
                    }
                }
            }
        } label: {
            HStack {
                Label("All Symbols", systemImage: "square.grid.3x3")
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(FeltTheme.identity)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 48)
            .background(FeltTheme.identityWash, in: .rect(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tracking.icon.allSymbols")
    }

    private var collectionColumns: [GridItem] {
        [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 260 : 150), spacing: 10)]
    }

    private var collections: some View {
        LazyVGrid(columns: collectionColumns, spacing: 10) {
            ForEach(TrackingIconCollection.available) { collection in
                let icons = emojiMode ? collection.emoji : collection.symbols
                if !icons.isEmpty {
                    NavigationLink {
                        pickerPage(collection.title) {
                            iconGrid(icons)
                        }
                    } label: {
                        collectionCard(collection.title, icons: icons.prefix(3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(collection.title)
                    .accessibilityIdentifier("tracking.icon.collection.\(collection.id)")
                }
            }
        }
    }

    private func collectionCard(_ title: String, icons: ArraySlice<String>) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                ForEach(icons, id: \.self) { icon in
                    TrackingIcon(value: icon)
                        .font(.title3)
                }
            }
            .foregroundStyle(FeltTheme.identity)
            .accessibilityHidden(true)
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(FeltTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(FeltTheme.mutedInk)
                    .accessibilityHidden(true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .background(FeltTheme.surface, in: .rect(cornerRadius: 12))
        .contentShape(Rectangle())
    }

    private var emojiInput: some View {
        // Give the field and action their own rows when the label needs more room.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            TextField("Enter an emoji", text: $emoji)
                .textFieldStyle(.roundedBorder)
            Button("Use Emoji") { choose(emoji) }
                .disabled(emoji.count != 1 || !TrackingIcon.isEmoji(emoji))
        }
    }

    private func iconSection(_ title: String, icons: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            iconGrid(icons)
        }
    }

    private func iconGrid(_ icons: [String]) -> some View {
        LazyVGrid(columns: iconColumns, spacing: 8) {
            ForEach(icons, id: \.self) { icon in
                iconButton(icon, selected: selection == icon) { TrackingIcon(value: icon) }
            }
        }
    }

    private var iconColumns: [GridItem] {
        [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 68 : 48), spacing: 8)]
    }

    private func catalogueGrid(_ symbols: [TrackingSymbolCatalogue.Symbol]) -> some View {
        LazyVGrid(columns: iconColumns, spacing: 8) {
            ForEach(symbols) { symbol in
                // Resolve the glyph as its cell comes into view instead of loading the whole library.
                if let name = symbol.availableName {
                    iconButton(name, selected: symbol.hasName(selection)) {
                        Image(systemName: name).symbolRenderingMode(.monochrome).accessibilityHidden(true)
                    }
                }
            }
        }
    }

    private func iconButton<Glyph: View>(_ icon: String, selected: Bool, @ViewBuilder glyph: () -> Glyph) -> some View {
        Button { choose(icon) } label: {
            glyph()
                .font(.title3)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(selected ? FeltTheme.identityWash : FeltTheme.surface, in: .rect(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(FeltTheme.identity)
        .accessibilityLabel(FeltTrackingSymbol(rawValue: icon)?.title ?? icon.replacingOccurrences(of: ".", with: " "))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("tracking.icon.\(icon)")
        .help(TrackingIcon.label(for: icon))
    }

    private func choose(_ value: String) {
        selection = value
        dismiss()
    }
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
            // The space between the label and preview belongs to the button too.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Icon")
        .accessibilityValue(TrackingIcon.label(for: icon))
        .accessibilityIdentifier("tracking.icon.field")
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
