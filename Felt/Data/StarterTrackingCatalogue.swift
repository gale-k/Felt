import CryptoKit
import Foundation

/// Stable keys and their source classifications live in the bundled catalogue.
struct StarterTrackingCatalogue: Decodable {
    enum Source: String, Decodable {
        case verifiedDaylio, unverifiedDaylio, originalFelt
    }

    struct Item: Decodable, Identifiable {
        let key: String
        let kind: TrackingKind
        let name: String
        let icon: String
        let color: String
        let aliases: [String]
        let source: Source
        let introduced: Int
        let home: String?
        let measurement: MeasurementConfiguration?
        let privateMeasurement: Bool?

        var id: UUID { StarterTrackingCatalogue.id(for: key) }
        var names: [String] { [name] + aliases }

        func content(order: Int, group: String = "") -> DefinitionContent {
            .init(kind: kind, name: name, icon: icon, colorHex: color, sortOrder: order,
                  group: home ?? group, measurement: measurement ?? .init())
        }
    }

    struct Group: Decodable, Identifiable {
        let key: String
        let name: String
        let icon: String
        let color: String
        let description: String
        let enabledByDefault: Bool
        let items: [String]
        let sensitiveByDefault: Bool?

        var bindingKey: String { "group." + key }
        var id: UUID { StarterTrackingCatalogue.id(for: bindingKey) }
    }

    let version: Int
    let groups: [Group]
    let items: [Item]

    static let bundled: Self = {
        guard let url = Bundle.main.url(forResource: "StarterTrackingCatalogue", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalogue = try? JSONDecoder().decode(Self.self, from: data) else {
            preconditionFailure("The bundled tracking catalogue is missing or invalid.")
        }
        return catalogue
    }()

    static let itemsByKey = Dictionary(uniqueKeysWithValues: bundled.items.map { ($0.key, $0) })

    static func items(in group: Group) -> [Item] { group.items.compactMap { itemsByKey[$0] } }

    // Matching the released catalogue against the legacy fingerprints keeps
    // historical UUIDs even when a starter has been renamed by the user.
    static let legacyIDs: [String: [UUID]] = {
        let starters = StarterDefinitions.all + GroupedLoggingStarters.items
        return Dictionary(uniqueKeysWithValues: bundled.items.map { item in
            let names = Set(item.names.map(normalize))
            let ids = starters.filter {
                $0.content.kind == item.kind && names.contains(normalize($0.content.name))
            }.map(\.id)
            return (item.key, ids)
        })
    }()

    static let legacyGroupIDs: [String: UUID] = {
        let groups = StarterDefinitions.groups.filter { $0.kind == .activity }.map { ($0.content.name, $0.id) }
            + GroupedLoggingStarters.newGroups.enumerated().map { (index, group) in
                (group.name, StarterDefinitions.identifier(9, index))
            }
        return Dictionary(uniqueKeysWithValues: groups)
    }()

    static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "’", with: "'")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    // Use a fixed Felt namespace and the permanent key. The name, ordering and
    // catalogue revision can change without changing an item's storage identity.
    static func id(for key: String) -> UUID {
        let digest = SHA256.hash(data: Data(("org.felt.starter-catalogue:" + key).utf8))
        let bytes = Array(digest.prefix(16))
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], (bytes[6] & 0x0f) | 0x80, bytes[7],
            (bytes[8] & 0x3f) | 0x80, bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}
