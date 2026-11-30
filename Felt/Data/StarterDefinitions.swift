import Foundation

enum StarterDefinitions {
    struct Starter {
        let id: UUID
        let content: DefinitionContent
    }

    static var all: [Starter] { moods + emotions + activities + measurements }

    private static let moods: [Starter] = MoodCategory.allCases.reversed().enumerated().map { order, category in
        Starter(
            id: identifier(1, category.score),
            content: DefinitionContent(
                kind: .mood, name: category.name, colorHex: category.colorHex,
                sortOrder: order, category: category
            )
        )
    }

    private static let emotions: [Starter] = [
        "Happiness", "Excitement", "Contentment", "Relaxation", "Hopefulness", "Pride",
        "Motivation", "Calmness", "Gratitude", "Boredom", "Tiredness", "Loneliness",
        "Anxiety", "Overwhelm", "Frustration", "Irritability", "Anger", "Sadness",
        "Guilt", "Embarrassment", "Disappointment", "Numbness", "Confusion", "Stress", "Vulnerability"
    ].enumerated().map { index, name in
        Starter(
            id: identifier(2, index),
            content: DefinitionContent(kind: .emotion, name: name, icon: "heart", sortOrder: index)
        )
    }

    // Keep these groups and their item positions stable for published starter IDs.
    private static let activityGroups: [(String, String, [String])] = [
        ("Social", "person.2", ["Friends", "Family", "Partner", "Alone time", "Socialising", "Quality time", "Arguments"]),
        ("Work and education", "graduationcap", ["Work", "University", "Lectures", "Studying", "Coursework", "Meetings", "Exams"]),
        ("Sleep", "moon", ["Good sleep", "Poor sleep", "Insomnia", "Naps", "Slept late", "Woke early"]),
        ("Exercise", "figure.walk", ["Gym", "Walking", "Running", "Cycling", "Swimming", "Stretching"]),
        ("Food and drinks", "cup.and.saucer", ["Cooking", "Takeaway", "Breakfast", "Snacks", "Coffee", "Energy drinks", "Alcohol"]),
        ("Mental wellbeing", "heart", ["Therapy", "Meditation", "Mindfulness", "Relaxation", "Self-care"]),
        ("Physical wellbeing", "cross.case", ["Headache", "Fatigue", "Nausea", "Cramps", "Illness", "Pain", "Medication"]),
        ("Productivity", "checklist", ["Cleaning", "Laundry", "Shopping", "Errands", "Procrastination"]),
        ("Hobbies", "book", ["Reading", "Gaming", "Programming", "Drawing", "Creative projects"]),
        ("Entertainment", "headphones", ["Music", "Films", "Television", "Podcasts"]),
        ("Environment", "cloud.sun", ["Sunshine", "Rain", "Cold weather", "Time outdoors"]),
        ("Travel and places", "location", ["Home", "University", "Travelling", "Holiday"])
    ]

    private static let activities: [Starter] = activityGroups.enumerated().flatMap { groupIndex, group in
        let (name, icon, items) = group
        return items.enumerated().map { index, activity in
            let slot = groupIndex * 100 + index
            return Starter(
                id: identifier(3, slot),
                content: DefinitionContent(kind: .activity, name: activity, icon: icon, sortOrder: slot, group: name)
            )
        }
    }

    private static let measurements: [Starter] = [
        "Energy", "Stress", "Anxiety", "Motivation", "Focus", "Productivity",
        "Sleep quality", "Physical pain", "Social energy", "Appetite", "Fatigue",
        "Confidence", "Irritability", "Overall wellbeing"
    ].enumerated().map { index, name in
        let configuration = name == "Sleep quality"
            ? MeasurementConfiguration(min: 1, max: 5)
            : MeasurementConfiguration(min: 0, max: 10)
        return Starter(
            id: identifier(4, index),
            content: DefinitionContent(
                kind: .measurement, name: name, icon: "gauge.with.dots.needle.50percent",
                sortOrder: index, measurement: configuration
            )
        )
    }

    private static func identifier(_ kind: UInt8, _ index: Int) -> UUID {
        UUID(uuid: (
            0xfb, 0xc8, 0xf9, 0x25, 0x5d, 0x54, 0x42, 0xf5,
            0xb3, 0xa7, 0xbf, 0x3e, 0x39, kind, UInt8(index >> 8), UInt8(index & 0xff)
        ))
    }
}
