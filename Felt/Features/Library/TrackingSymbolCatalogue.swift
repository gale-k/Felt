import Foundation

/// The bundled index contains symbol names and search metadata. The system supplies the artwork.
struct TrackingSymbolCatalogue: Sendable {
    struct Category: Decodable, Identifiable, Sendable {
        let id: String
        let title: String
        let icon: String
    }

    struct Symbol: Decodable, Identifiable, Sendable {
        let name: String
        let categories: [String]
        let search: [String]?
        let aliases: [String]?
        let iOS: [Int]?
        let macOS: [Int]?

        var id: String { name }

        var availableName: String? {
            // Renamed symbols can still be picked under the name used on this OS.
            if TrackingIcon.hasSymbol(name) { return name }
            return aliases?.first(where: TrackingIcon.hasSymbol)
        }

        func hasName(_ name: String) -> Bool {
            self.name == name || aliases?.contains(name) == true
        }

        func isAvailable(on version: OperatingSystemVersion) -> Bool {
            #if os(macOS)
            let minimum = macOS
            #else
            let minimum = iOS
            #endif
            guard let minimum, minimum.count == 2 else { return true }
            return (minimum[0], minimum[1]) <= (version.majorVersion, version.minorVersion)
        }
    }

    private struct Index: Decodable {
        let categories: [Category]
        let symbols: [Symbol]
    }

    private struct Entry: Sendable {
        let symbol: Symbol
        let text: String
    }

    let categories: [Category]
    private let grouped: [String: [Symbol]]
    private let index: [Entry]

    // Decode and normalize search terms once, off the main actor, when the picker first opens.
    static let load: Task<Self?, Never> = Task.detached(priority: .userInitiated) {
        guard let url = Bundle.main.url(forResource: "TrackingSymbols", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let source = try? JSONDecoder().decode(Index.self, from: data) else { return nil }
        return Self(source: source, version: ProcessInfo.processInfo.operatingSystemVersion)
    }

    private init(source: Index, version: OperatingSystemVersion) {
        let symbols = source.symbols.filter { $0.isAvailable(on: version) }
        let categoryIDs = Set(source.categories.map(\.id))
        var grouped: [String: [Symbol]] = [:]
        for symbol in symbols {
            let tags = symbol.search ?? []
            let groups = symbol.categories.filter(categoryIDs.contains)
            for category in groups { grouped[category, default: []].append(symbol) }
            if groups.isEmpty { grouped["other", default: []].append(symbol) }
            if tags.contains("animals") { grouped["animals", default: []].append(symbol) }
            if tags.contains("food") || tags.contains("drink") { grouped["food", default: []].append(symbol) }
        }
        self.grouped = grouped
        categories = source.categories.filter { grouped[$0.id]?.isEmpty == false }
        index = symbols.map { symbol in
            let words = [symbol.name] + (symbol.aliases ?? []) + (symbol.search ?? [])
            return Entry(symbol: symbol, text: Self.normalized(words.joined(separator: " ")))
        }
    }

    func symbols(in category: Category) -> [Symbol] { grouped[category.id] ?? [] }

    func matches(_ query: String, excluding names: Set<String>) -> [Symbol] {
        let tokens = Self.normalized(query).split(whereSeparator: \.isWhitespace)
        guard !tokens.isEmpty else { return [] }
        return index.compactMap { entry in
            guard tokens.allSatisfy({ entry.text.contains($0) }),
                  !names.contains(entry.symbol.name),
                  entry.symbol.aliases?.contains(where: names.contains) != true else { return nil }
            return entry.symbol
        }
    }

    private static func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: ".", with: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
    }
}
