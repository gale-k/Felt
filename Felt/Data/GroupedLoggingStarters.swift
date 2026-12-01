import Foundation

/// Preset updates are separate from the v2 starter fingerprints used by migration.
enum GroupedLoggingStarters {
    static let sectionOrder = ["Sleep", "Health", "Hobbies", "Social", "Food", "Chores", "Better Me", "Productivity"]

    static let newGroups: [(name: String, icon: String, colour: String)] = [
        ("Health", "heart.text.square", "#83A593"),
        ("Food", "fork.knife", "#BC936C"),
        ("Chores", "washer", "#A48BB4"),
        ("Better Me", "leaf", "#8BA78F")
    ]

    private static let moves = [
        "Exercise": "Health", "Physical wellbeing": "Health", "Entertainment": "Hobbies",
        "Food and drinks": "Food", "Mental wellbeing": "Better Me", "Work and education": "Productivity"
    ]

    static func destination(for content: DefinitionContent) -> String? {
        if let move = moves[content.group] { return move }
        if content.group == "Productivity", ["Cleaning", "Laundry", "Shopping", "Errands"].contains(content.name) {
            return "Chores"
        }
        if content.group == "Environment", content.name == "Time outdoors" { return "Better Me" }
        return nil
    }

    // Search accepts common variants while each observation keeps one definition ID.
    private static let aliasSets = [
        ["Nap", "Naps"], ["Woke early", "Woke up early"], ["Slept late", "Slept in"],
        ["Television", "Watching TV"], ["Work", "Working"], ["Creative projects", "Creative project"],
        ["Arguments", "Argument"], ["Socialising", "Social event", "Socializing"],
        ["Cooking", "Home cooking"], ["Energy drink", "Energy drinks"],
        ["Medication", "Took medication"], ["Illness", "Feeling ill"], ["Pain", "Physical pain"],
        ["Procrastination", "Procrastinating"], ["Uncertain", "Unsure"]
    ]

    static func names(matching name: String) -> [String] {
        aliasSets.first { names in names.contains { $0.localizedStandardCompare(name) == .orderedSame } } ?? [name]
    }

    private typealias Activity = (Int, String, String)
    // Explicit slots keep IDs stable when additional starters are added in later releases.
    private static let additional: [(String, [Activity])] = [
        ("Sleep", [
            (0, "Early bedtime", "bed.double.circle.fill"), (1, "Late bedtime", "clock.badge.exclamationmark.fill"),
            (2, "Restless sleep", "waveform.path")
        ]),
        ("Health", [
            (10, "Exercise", "figure.strengthtraining.traditional"), (11, "Drank water", "drop.fill"),
            (12, "Rest day", "figure.cooldown")
        ]),
        ("Hobbies", [
            (20, "Photography", "camera.fill"), (21, "Writing", "pencil.and.outline"), (22, "Gardening", "leaf.circle.fill")
        ]),
        ("Social", [
            (30, "Date night", "heart.circle.fill"), (31, "Phone call", "phone.fill"), (32, "Messaging", "message.fill")
        ]),
        ("Food", [
            (40, "Healthy food", "leaf.arrow.triangle.circlepath"), (41, "Lunch", "sun.max.circle.fill"), (42, "Dinner", "fork.knife.circle.fill"),
            (43, "Eating out", "fork.knife.circle"), (44, "Tea", "mug.fill")
        ]),
        ("Chores", [
            (50, "Washing dishes", "sink.fill"), (51, "Tidying", "shippingbox.fill"), (52, "Organising", "folder.fill")
        ]),
        ("Better Me", [
            (60, "Journaling", "book.closed.fill"), (61, "Personal development", "arrow.up.right"),
            (62, "Skincare", "drop.circle.fill"), (63, "Shower", "shower.fill"), (64, "Personal achievement", "trophy.fill")
        ]),
        ("Productivity", [
            (70, "Planning", "calendar"), (71, "Completed tasks", "checkmark.circle.fill")
        ])
    ]

    // Early grouped previews already seeded these six activity icons on device.
    static let previousIcons: [Int: String] = [
        0: "bed.double.fill", 1: "clock.fill", 12: "bed.double.fill",
        22: "leaf.fill", 40: "carrot.fill", 41: "fork.knife"
    ]

    static let items = additional.flatMap { group, items in
        items.map { slot, name, icon in
            StarterDefinitions.Starter(
                id: StarterDefinitions.identifier(7, slot),
                content: .init(kind: .activity, name: name, icon: icon, sortOrder: 2_000 + slot, group: group)
            )
        }
    } + [
        StarterDefinitions.Starter(
            id: StarterDefinitions.identifier(8, 0),
            content: .init(kind: .emotion, name: "Desperate", icon: "exclamationmark.triangle.fill",
                           sortOrder: 999, group: "Sadness and disconnection")
        )
    ]
}
