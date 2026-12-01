import Foundation
import SwiftData

enum SelectionStyle: String, Codable, CaseIterable, Identifiable {
    case pills, tiles, circles
    var id: Self { self }
    var title: String {
        switch self {
        case .pills: "Pills"
        case .tiles: "Icon tiles"
        case .circles: "Circle tiles"
        }
    }
}

enum SelectionSource: String, Codable, CaseIterable, Identifiable {
    case suggested, favourites, recent, library
    var id: Self { self }

    var title: String {
        switch self {
        case .suggested: "Suggested"
        case .favourites: "Favourites only"
        case .recent: "Recently used"
        case .library: "Complete grouped library"
        }
    }
}

struct SelectionConfiguration: Codable, Equatable {
    var style: SelectionStyle
    var source: SelectionSource = .suggested
    var opensSheet = false
    var startsCollapsed = false

    static func defaults(for kind: TrackingKind) -> Self {
        Self(style: .tiles)
    }
}

/// Store selection preferences alongside the library using a single stable record.
/// Primitive attributes keep these preferences eligible for future private sync.
@Model
final class TrackingPreferences {
    static let recordID = UUID(uuid: (0x7d, 0x19, 0x90, 0x97, 0xa1, 0x34, 0x46, 0x97, 0x81, 0x6b, 0x5a, 0xb4, 0x32, 0x10, 0x98, 0xf2))

    private(set) var id: UUID = UUID()
    private(set) var starterRevision = 0
    private var emotionStyle = SelectionStyle.pills.rawValue
    private var activityStyle = SelectionStyle.tiles.rawValue
    private var emotionSource = SelectionSource.suggested.rawValue
    private var activitySource = SelectionSource.suggested.rawValue
    private var emotionSheet = false
    private var activitySheet = false
    private var emotionCollapsed = false
    private var activityCollapsed = false

    init() {
        id = Self.recordID
        // Assign the new default only to fresh preference records. The stored
        // property default is kept for schema compatibility with v2.
        emotionStyle = SelectionStyle.tiles.rawValue
    }

    func markSeedRevision(_ revision: Int) { starterRevision = revision }

    func configuration(for kind: TrackingKind) -> SelectionConfiguration {
        if kind == .activity {
            SelectionConfiguration(
                style: SelectionStyle(rawValue: activityStyle) ?? .tiles,
                source: SelectionSource(rawValue: activitySource) ?? .suggested,
                opensSheet: activitySheet, startsCollapsed: activityCollapsed
            )
        } else {
            SelectionConfiguration(
                style: SelectionStyle(rawValue: emotionStyle) ?? .pills,
                source: SelectionSource(rawValue: emotionSource) ?? .suggested,
                opensSheet: emotionSheet, startsCollapsed: emotionCollapsed
            )
        }
    }

    func apply(_ configuration: SelectionConfiguration, for kind: TrackingKind) {
        if kind == .activity {
            activityStyle = configuration.style.rawValue
            activitySource = configuration.source.rawValue
            activitySheet = configuration.opensSheet
            activityCollapsed = configuration.startsCollapsed
        } else {
            emotionStyle = configuration.style.rawValue
            emotionSource = configuration.source.rawValue
            emotionSheet = configuration.opensSheet
            emotionCollapsed = configuration.startsCollapsed
        }
    }
}
