import Foundation

enum StarterDefinitions {
    struct Starter {
        let id: UUID
        let content: DefinitionContent
        var legacy: DefinitionContent?
    }

    struct Group {
        let id: UUID
        let kind: TrackingKind
        let content: TrackingGroupContent
    }

    static let revision = 7
    static let all = moods + emotions + activities + measurements
    static let groups = emotionGroups.enumerated().map { index, group in
        Group(id: identifier(5, index), kind: .emotion,
              content: .init(name: group.name, icon: group.icon, colorHex: group.colour, sortOrder: index))
    } + activityGroups.enumerated().map { index, group in
        Group(id: identifier(6, index), kind: .activity,
              content: .init(name: group.name, icon: group.icon, colorHex: group.colour, sortOrder: index))
    }

    static func quickIDs(for kind: TrackingKind) -> [UUID] {
        switch kind {
        case .emotion: [0, 7, 10, 12, 1, 17, 109, 8].map { identifier(2, $0) }
        case .activity: [800, 301, 100, 404, 0, 503].map { identifier(3, $0) }
        default: []
        }
    }

    private static let moods: [Starter] = MoodCategory.allCases.reversed().enumerated().map { order, category in
        Starter(
            id: identifier(1, category.score),
            content: DefinitionContent(
                kind: .mood, name: category.name, colorHex: category.colorHex,
                sortOrder: order, category: category
            )
        )
    }

    // Original slots 0–24 belong to existing UUIDs. New emotions use explicit slots
    // so that moving a definition in this catalogue can never change its identity.
    private static let legacyEmotionNames = [
        "Happiness", "Excitement", "Contentment", "Relaxation", "Hopefulness", "Pride",
        "Motivation", "Calmness", "Gratitude", "Boredom", "Tiredness", "Loneliness",
        "Anxiety", "Overwhelm", "Frustration", "Irritability", "Anger", "Sadness",
        "Guilt", "Embarrassment", "Disappointment", "Numbness", "Confusion", "Stress", "Vulnerability"
    ]

    private typealias EmotionSeedGroup = (name: String, icon: String, colour: String, items: [(Int, String, String)])
    private static let emotionGroups: [EmotionSeedGroup] = [
        ("Joy and positivity", "sun.max", "#C89763", [
            (0, "Happy", "sun.max.fill"), (1, "Excited", "party.popper.fill"), (2, "Content", "face.smiling"),
            (4, "Hopeful", "sparkles"), (5, "Proud", "trophy.fill"), (8, "Grateful", "heart.fill"),
            (100, "Amused", "face.smiling.inverse"), (101, "Playful", "balloon.fill")
        ]),
        ("Peace and comfort", "leaf", "#83A593", [
            (3, "Relaxed", "cup.and.saucer.fill"), (7, "Calm", "water.waves"), (102, "Peaceful", "leaf.fill"),
            (103, "Safe", "shield.checkered"), (104, "Comforted", "hands.sparkles"),
            (105, "Loved", "heart.circle.fill"), (106, "Affectionate", "heart.text.square.fill"),
            (107, "Relieved", "wind")
        ]),
        ("Energy and motivation", "bolt", "#C59A69", [
            (6, "Motivated", "flame.fill"), (109, "Focused", "scope"), (110, "Energetic", "bolt.fill"),
            (111, "Inspired", "lightbulb.fill"), (112, "Productive", "checkmark.seal.fill"),
            (113, "Determined", "flag.fill"), (114, "Curious", "magnifyingglass"), (115, "Confident", "star.fill")
        ]),
        ("Anxiety and stress", "waveform", "#A48BB4", [
            (12, "Anxious", "waveform.path"), (23, "Stressed", "cloud.bolt.fill"),
            (13, "Overwhelmed", "square.stack.3d.up.fill"), (116, "Worried", "cloud.fill"),
            (117, "Restless", "arrow.left.and.right"), (118, "Nervous", "exclamationmark.circle"),
            (119, "Afraid", "eye"), (120, "Insecure", "shield.slash")
        ]),
        ("Sadness and disconnection", "cloud.rain", "#829BB6", [
            (17, "Sad", "cloud.rain.fill"), (11, "Lonely", "person.crop.circle"),
            (21, "Numb", "circle.dashed"), (20, "Disappointed", "hand.thumbsdown"),
            (121, "Empty", "circle"), (122, "Hopeless", "sun.horizon"),
            (123, "Disconnected", "person.crop.circle.badge.minus"), (24, "Vulnerable", "heart.slash"),
            (124, "Miserable", "cloud.heavyrain.fill")
        ]),
        ("Anger and frustration", "flame", "#BC827F", [
            (16, "Angry", "flame.circle.fill"), (14, "Frustrated", "exclamationmark.bubble.fill"),
            (15, "Irritable", "bolt.circle"), (125, "Annoyed", "exclamationmark.triangle"),
            (126, "Resentful", "cloud.bolt.rain.fill"), (127, "Bitter", "burst"), (128, "Impatient", "timer")
        ]),
        ("Fatigue and low energy", "moon.zzz", "#9795AF", [
            (10, "Tired", "moon.zzz.fill"), (129, "Exhausted", "battery.0percent"),
            (130, "Drained", "battery.25percent"), (131, "Sleepy", "bed.double.fill"),
            (132, "Unmotivated", "battery.50percent"), (133, "Sluggish", "tortoise.fill")
        ]),
        ("Complex and reflective feelings", "text.bubble", "#B394A0", [
            (9, "Bored", "ellipsis.circle"), (22, "Confused", "questionmark.circle"),
            (18, "Guilty", "heart.slash.circle"), (19, "Embarrassed", "eye.slash"),
            (134, "Ashamed", "person.crop.circle.badge.exclamationmark"),
            (135, "Nostalgic", "clock.arrow.circlepath"), (136, "Jealous", "eye.fill"),
            (137, "Indifferent", "minus.circle"), (138, "Surprised", "exclamationmark.circle.fill"),
            (139, "Uncertain", "questionmark.diamond"), (140, "Conflicted", "arrow.triangle.branch")
        ])
    ]

    private static let emotions: [Starter] = emotionGroups.enumerated().flatMap { groupIndex, group in
        group.items.enumerated().map { order, item in
            let (id, name, symbol) = item
            let legacy = legacyEmotionNames.indices.contains(id)
                ? DefinitionContent(kind: .emotion, name: legacyEmotionNames[id], icon: "heart", sortOrder: id)
                : nil
            return Starter(
                id: identifier(2, id),
                content: DefinitionContent(kind: .emotion, name: name, icon: symbol,
                                           sortOrder: groupIndex * 100 + order, group: group.name),
                legacy: legacy
            )
        }
    }

    private typealias ActivitySeedGroup = (name: String, icon: String, colour: String, items: [(String, String)])
    // Keep both group and item positions stable for published activity UUIDs.
    private static let activityGroups: [ActivitySeedGroup] = [
        ("Social", "person.2", "#A58BB5", [
            ("Friends", "person.2.fill"), ("Family", "person.3.fill"), ("Partner", "heart.fill"),
            ("Alone time", "person.fill"), ("Socialising", "quote.bubble.fill"),
            ("Quality time", "clock.fill"), ("Arguments", "bubble.left.and.exclamationmark.bubble.right.fill")
        ]),
        ("Work and education", "graduationcap", "#859AB6", [
            ("Work", "briefcase.fill"), ("University", "building.columns.fill"), ("Lectures", "person.crop.rectangle.fill"),
            ("Studying", "graduationcap.fill"), ("Coursework", "doc.text.fill"),
            ("Meetings", "person.2.wave.2.fill"), ("Exams", "pencil.and.list.clipboard")
        ]),
        ("Sleep", "moon", "#9794B4", [
            ("Good sleep", "bed.double.fill"), ("Poor sleep", "moon.zzz.fill"), ("Insomnia", "moon.stars.fill"),
            ("Naps", "powersleep"), ("Slept late", "alarm.fill"), ("Woke early", "sunrise.fill")
        ]),
        ("Exercise", "figure.walk", "#7CA18F", [
            ("Gym", "dumbbell.fill"), ("Walking", "figure.walk"), ("Running", "figure.run"),
            ("Cycling", "bicycle"), ("Swimming", "figure.pool.swim"), ("Stretching", "figure.flexibility")
        ]),
        ("Food and drinks", "cup.and.saucer", "#BC936C", [
            ("Cooking", "frying.pan.fill"), ("Takeaway", "takeoutbag.and.cup.and.straw.fill"),
            ("Breakfast", "fork.knife"), ("Snacks", "carrot.fill"), ("Coffee", "cup.and.saucer.fill"),
            ("Energy drinks", "bolt.fill"), ("Alcohol", "wineglass.fill")
        ]),
        ("Mental wellbeing", "heart", "#8BA78F", [
            ("Therapy", "bubble.left.and.bubble.right.fill"), ("Meditation", "figure.mind.and.body"),
            ("Mindfulness", "brain.head.profile"), ("Relaxation", "leaf.fill"), ("Self-care", "hands.sparkles")
        ]),
        ("Physical wellbeing", "cross.case", "#B68592", [
            ("Headache", "brain"), ("Fatigue", "battery.25percent"), ("Nausea", "face.dashed"),
            ("Cramps", "waveform.path.ecg"), ("Illness", "cross.case.fill"), ("Pain", "bandage.fill"),
            ("Medication", "pill.fill")
        ]),
        ("Productivity", "checklist", "#9B9E7D", [
            ("Cleaning", "sparkle"), ("Laundry", "washer.fill"), ("Shopping", "cart.fill"),
            ("Errands", "checklist"), ("Procrastination", "hourglass")
        ]),
        ("Hobbies", "book", "#A98EAD", [
            ("Reading", "book.fill"), ("Gaming", "gamecontroller.fill"),
            ("Programming", "chevron.left.forwardslash.chevron.right"),
            ("Drawing", "paintbrush.pointed.fill"), ("Creative projects", "paintpalette.fill")
        ]),
        ("Entertainment", "headphones", "#A693BA", [
            ("Music", "music.note"), ("Films", "film.fill"), ("Television", "tv.fill"), ("Podcasts", "mic.fill")
        ]),
        ("Environment", "cloud.sun", "#83A29E", [
            ("Sunshine", "sun.max.fill"), ("Rain", "cloud.rain.fill"), ("Cold weather", "snowflake"),
            ("Time outdoors", "tree.fill")
        ]),
        ("Travel and places", "location", "#87A2B6", [
            ("Home", "house.fill"), ("University", "mappin.circle.fill"),
            ("Travelling", "train.side.front.car"), ("Holiday", "suitcase.fill")
        ])
    ]

    private static let activities: [Starter] = activityGroups.enumerated().flatMap { groupIndex, group in
        group.items.enumerated().map { index, item in
            let slot = groupIndex * 100 + index
            let original = DefinitionContent(kind: .activity, name: item.0, icon: group.icon, sortOrder: slot, group: group.name)
            var updated = original
            updated.icon = item.1
            return Starter(id: identifier(3, slot), content: updated, legacy: original)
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

    static func identifier(_ kind: UInt8, _ index: Int) -> UUID {
        UUID(uuid: (
            0xfb, 0xc8, 0xf9, 0x25, 0x5d, 0x54, 0x42, 0xf5,
            0xb3, 0xa7, 0xbf, 0x3e, 0x39, kind, UInt8(index >> 8), UInt8(index & 0xff)
        ))
    }
}
