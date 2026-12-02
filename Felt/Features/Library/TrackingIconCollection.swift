import Foundation

/// A collection's first few choices also serve as its preview in the picker.
struct TrackingIconCollection: Identifiable {
    let title: String
    let symbols: [String]
    let emoji: [String]

    var id: String { title }

    // Stable Felt and system symbol names share the existing icon field.
    static let all: [Self] = [
        .init(title: "Hearts & Hugs", symbols: [
            "heart", "hands.sparkles", "person.2.fill", "heart.fill", "heart.circle.fill",
            "heart.text.square.fill", "heart.slash", "heart.slash.circle", "heart.rectangle",
            "suit.heart", "hand.draw", "hand.thumbsup", "hand.thumbsdown", "hands.clap",
            "hand.wave", "person", "person.fill", "person.2", "person.3.fill", "person.2.wave.2.fill",
            "person.crop.circle", "person.crop.circle.badge.minus", "person.crop.circle.badge.exclamationmark",
            "person.2.circle", "figure.2.and.child.holdinghands"
        ], emoji: ["💛", "🫂", "🫶", "🤍", "💜", "💗", "💞", "🤝", "👋", "💌"]),
        .init(title: "Little Faces", symbols: [
            "face.smiling", "face.dashed", "eye", "face.smiling.inverse", "eyes", "eye.fill",
            "eye.slash", "eye.circle", "mouth", FeltTrackingSymbol.tongue.rawValue, FeltTrackingSymbol.tongueFace.rawValue,
            "nose", "ear", "eyebrow", "mustache",
            "eyeglasses", "sunglasses", "theatermasks", "theatermasks.fill", "facemask"
        ], emoji: ["😊", "😌", "🥹", "🙃", "😅", "🥺", "😴", "🫠", "🤭", "😶‍🌫️", "😵‍💫", "🥰", "😢", "😤", "👅", "😛"]),
        .init(title: "Moon & Stars", symbols: [
            "moon.stars.fill", "sparkles", "star", "moon", "moon.fill", "moon.stars", "moon.zzz",
            "moon.zzz.fill", "moonphase.new.moon", "moonphase.waxing.crescent", "moonphase.first.quarter",
            "moonphase.waxing.gibbous", "moonphase.full.moon", "moonphase.waning.gibbous",
            "moonphase.last.quarter", "moonphase.waning.crescent", "star.fill", "star.circle",
            "star.leadinghalf.filled", "staroflife", "sparkle", "wand.and.stars", "wand.and.stars.inverse",
            "sun.and.horizon", "suit.diamond"
        ], emoji: ["🌙", "✨", "⭐", "🌟", "🌛", "🌕", "🌑", "🪐", "🌌", "🔮"]),
        .init(title: "Skies & Seasons", symbols: [
            "cloud.sun", "cloud.rain.fill", "wind", "sun.max", "sun.max.fill", "sunrise.fill",
            "sunset", "sun.haze", "sun.horizon", "sun.dust", "cloud", "cloud.fill", "cloud.rain",
            "cloud.drizzle", "cloud.heavyrain.fill", "cloud.bolt.fill", "cloud.bolt.rain.fill",
            "cloud.fog", "cloud.snow", "snow", "snowflake", "umbrella", "rainbow", "thermometer.sun",
            "thermometer.snowflake", "drop.fill", "water.waves", "wind.snow"
        ], emoji: ["🌤️", "🌧️", "🌈", "☀️", "🌦️", "⛈️", "🌫️", "❄️", "💧", "🌊"]),
        .init(title: "Botanicals", symbols: [
            "leaf", "camera.macro", "tree", "leaf.fill", "leaf.circle", "leaf.arrow.triangle.circlepath",
            "tree.fill", "tree.circle", "tree.circle.fill", "camera.macro.circle",
            "leaf.circle.fill", "mountain.2", "mountain.2.fill"
        ], emoji: ["🌿", "🌷", "🍄", "🌱", "🍃", "🍂", "🍁", "🌻", "🌸", "🪴", "🌵", "🪻", "🌼", "💐"]),
        .init(title: "Animal Friends", symbols: [
            "pawprint.fill", "bird", "cat", "pawprint", "pawprint.circle", "cat.fill", "dog", "dog.fill",
            "bird.fill", "hare", "hare.fill", "tortoise", "tortoise.fill", "ant", "ant.fill",
            "ladybug", "ladybug.fill", "lizard", "fish", "fish.fill", "fossil.shell", "fossil.shell.fill"
        ], emoji: ["🐾", "🐈", "🐦", "🐕", "🐇", "🦔", "🦊", "🐢", "🦋", "🐝", "🐌", "🐞", "🦦", "🐠"]),
        .init(title: "Cozy Corners", symbols: [
            "house.fill", "lamp.table", "bed.double.fill", "house", "lamp.floor", "lamp.desk", "sofa",
            "chair.lounge", "bed.double", "lamp.table.fill", "fireplace", "lightbulb.fill", "alarm.fill", "powersleep",
            "washer.fill", "basket", "basket.fill", "bathtub", "shower", "door.left.hand.closed",
            "window.vertical.closed", "key", "gift", "balloon.fill"
        ], emoji: ["🏡", "🕯️", "🛋️", "🛏️", "🧦", "🧸", "🧺", "🫧", "🪞", "🎁", "🎈"]),
        .init(title: "Café & Kitchen", symbols: [
            "cup.and.saucer.fill", "mug", "birthday.cake", "cup.and.saucer", "mug.fill", "fork.knife",
            "fork.knife.circle", "frying.pan", "frying.pan.fill", "cooktop", "oven", "takeoutbag.and.cup.and.straw.fill",
            "waterbottle", "wineglass", "wineglass.fill", "carrot", "carrot.fill", "cup.and.heat.waves", "popcorn", "cart.fill"
        ], emoji: ["☕️", "🫖", "🍰", "🍵", "🥐", "🍓", "🍎", "🥣", "🍜", "🍪", "🧁", "🫐", "🥛", "🍷"]),
        .init(title: "Paper & Ink", symbols: [
            "book", "pencil", "envelope", "book.fill", "book.closed", "books.vertical", "text.book.closed",
            "bookmark", "bookmark.fill", "note.text", "note", "pencil.and.scribble", "pencil.and.list.clipboard",
            "highlighter", "scribble", "paperclip", "scissors", "doc.text.fill", "doc.richtext", "list.bullet.rectangle",
            "checklist", "calendar", "calendar.day.timeline.left", "ruler", "graduationcap", "graduationcap.fill",
            "briefcase.fill", "folder", "tray", "newspaper"
        ], emoji: ["📚", "✏️", "✉️", "📖", "📝", "📓", "🖋️", "📎", "📌", "🗓️", "✂️", "🎓"]),
        .init(title: "Studio & Sound", symbols: [
            "paintpalette.fill", "headphones", "camera.fill", "paintpalette", "paintbrush", "paintbrush.pointed.fill",
            "pencil.tip", "photo", "photo.on.rectangle", "camera.aperture", "camera", "music.note",
            "music.note.list", "music.mic", "mic.fill", "guitars", "pianokeys", "tuningfork",
            "waveform", "film.fill", "tv.fill", "chevron.left.forwardslash.chevron.right",
            "bubble.left.and.bubble.right.fill", "quote.bubble.fill", "text.bubble",
            "exclamationmark.bubble.fill", "bubble.left.and.exclamationmark.bubble.right.fill"
        ], emoji: ["🎨", "🎧", "📷", "🖌️", "🧵", "🧶", "🎵", "🎸", "🎹", "🎙️", "🎬", "📺"]),
        .init(title: "Little Adventures", symbols: [
            "map", "tent", "suitcase.fill", "map.fill", "location", "location.north.line", "mappin.circle.fill",
            "binoculars", "backpack", "signpost.right.and.left", "parkingsign.circle", "globe.europe.africa.fill",
            "globe.americas", "safari", "building.columns.fill", "person.crop.rectangle.fill", "building.2",
            "train.side.front.car", "tram", "car.side", "bus", "airplane", "ferry", "sailboat", "beach.umbrella",
            "flag.fill", "figure.hiking"
        ], emoji: ["🗺️", "⛺️", "🧳", "🏔️", "🌲", "🏕️", "🎒", "🚂", "🚲", "⛵", "✈️", "🧭"]),
        .init(title: "Play & Motion", symbols: [
            "figure.walk", "gamecontroller.fill", "party.popper.fill", "figure.run", "bicycle",
            "figure.pool.swim", "figure.flexibility", "figure.dance", "figure.yoga", "figure.roll",
            "figure.cooldown", "figure.jumprope", "figure.climbing", "dumbbell.fill", "tennisball",
            "basketball", "soccerball", "skateboard", "dice", "puzzlepiece", "trophy.fill", "medal",
            "crown.fill", "balloon.2", "party.popper"
        ], emoji: ["🏃", "🎮", "🎉", "🧩", "🎲", "🎯", "🛼", "⚽", "🧘", "🏊", "🏅", "🪁"]),
        .init(title: "Body & Care", symbols: [
            "bandage.fill", "brain.head.profile", "figure.mind.and.body", FeltTrackingSymbol.copperIUD.rawValue,
            FeltTrackingSymbol.hormonalIUD.rawValue, "brain", "brain.fill",
            "cross.case", "cross.case.fill", "pills", "pill.fill", "stethoscope", "cross.vial",
            "heart.circle", "waveform.path", "waveform.path.ecg", "lungs", "hand.raised", "hand.raised.fill",
            "allergens", "comb", "shield.checkered", "shield.slash", "bubbles.and.sparkles",
            "battery.0percent", "battery.25percent", "battery.50percent", "gauge.with.dots.needle.50percent"
        ], emoji: ["🩹", "🧠", "🩺", "💊", "🫀", "🪥", "🧴", "🧼", "🚿", "🌡️", "🤲"]),
        .init(title: "Shapes & Marks", symbols: [
            "seal", "circle.dashed", "bolt", "circle", "circle.lefthalf.filled", "circle.hexagongrid",
            "capsule", "diamond", "triangle", "square.stack.3d.up.fill", "hexagon", "octagon",
            "burst", "asterisk", "asterisk.circle", "infinity", "checkmark.seal.fill", "ellipsis.circle", "minus.circle",
            "questionmark.circle", "questionmark.diamond", "exclamationmark.circle", "exclamationmark.circle.fill",
            "exclamationmark.triangle", "arrow.triangle.branch", "arrow.left.and.right", "clock.arrow.circlepath",
            "clock.fill", "timer", "hourglass", "scope", "magnifyingglass", "bolt.fill", "bolt.circle",
            "flame", "flame.fill", "flame.circle.fill"
        ], emoji: ["🔸", "♾️", "⚡", "✔️", "➰", "❔", "❕", "🔹", "🔘", "🔥", "⏳"])
    ]

    // Resolve availability once so typing in Search doesn't reload every glyph.
    static let available: [Self] = all.map { collection in
        let supported = collection.symbols.filter { FeltTrackingSymbol(rawValue: $0) != nil || TrackingIcon.hasSymbol($0) }
        return Self(title: collection.title, symbols: supported, emoji: collection.emoji)
    }

    func matchingSymbols(_ query: String) -> [String] {
        if title.localizedStandardContains(query) { return symbols }
        return symbols.filter {
            $0.localizedStandardContains(query)
                || $0.replacingOccurrences(of: ".", with: " ").localizedStandardContains(query)
                || FeltTrackingSymbol(rawValue: $0)?.matches(query) == true
        }
    }
}
