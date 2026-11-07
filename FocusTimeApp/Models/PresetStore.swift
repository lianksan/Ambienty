import Foundation

/// A saved mix: which sounds play and how loud.
struct Preset: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    /// SF Symbol shown above the name; nil for presets saved before icons existed
    var icon: String?
    /// Sound id → volume (older presets used sound names, which still resolve)
    var volumes: [String: Float]
    /// Set while the preset sits in the archive; archived presets are hidden from the picker
    var archivedAt: Date?

    /// Sounds of the preset in a stable order, skipping ones that no longer exist.
    var sounds: [(sound: Sound, volume: Float)] {
        allSounds.compactMap { sound in (volumes[sound.id] ?? volumes[sound.name]).map { (sound, $0) } }
    }

    /// Icon to show, falling back for presets without one
    var symbol: String { icon ?? Self.defaultIcon }

    static let defaultIcon = "sparkles"
    /// Fixed icon of the user's own mix (Custom), which is not a saved preset
    static let customIcon = "hammer.fill"

    /// Icons to pick from, grouped as the picker shows them
    static let iconSections: [(title: String, icons: [String])] = [
        ("Nature", ["tree.fill", "leaf.fill", "mountain.2.fill", "tent.fill", "flame.fill", "camera.macro",
                    "laurel.leading", "carrot.fill", "globe.europe.africa.fill"]),
        ("Animals", ["bird.fill", "pawprint.fill", "cat.fill", "dog.fill", "hare.fill", "tortoise.fill",
                     "fish.fill", "ladybug.fill", "ant.fill"]),
        ("Weather", ["cloud.rain.fill", "cloud.bolt.rain.fill", "cloud.fog.fill", "cloud.fill", "cloud.snow.fill", "cloud.sun.fill",
                     "snowflake", "wind", "tornado", "rainbow", "sun.max.fill", "sunrise.fill",
                     "sunset.fill", "moon.fill", "moon.stars.fill", "thermometer.snowflake", "bolt.fill", "sparkle"]),
        ("Water", ["drop.fill", "drop.halffull", "humidity.fill", "water.waves", "bubbles.and.sparkles.fill", "shower.fill",
                   "bathtub.fill", "sailboat.fill", "ferry.fill", "beach.umbrella.fill"]),
        ("Places & travel", ["house.fill", "bed.double.fill", "sofa.fill", "fireplace.fill", "lamp.desk.fill", "cup.and.saucer.fill",
                             "building.2.fill", "building.columns.fill", "books.vertical.fill", "tram.fill", "train.side.front.car", "bus.fill",
                             "car.fill", "bicycle", "airplane", "map.fill", "globe.americas.fill"]),
        ("Focus", ["book.fill", "laptopcomputer", "brain.head.profile", "lightbulb.fill", "target", "hourglass",
                   "pencil.and.scribble", "paintbrush.pointed.fill", "graduationcap.fill", "puzzlepiece.fill", "gamecontroller.fill", "eye.fill"]),
        ("Calm & mood", ["figure.mind.and.body", "figure.yoga", "figure.walk", "zzz", "heart.fill", "star.fill",
                         "sparkles", "infinity", "hand.raised.fill", "gift.fill", "crown.fill", "bell.fill"]),
        ("Music", ["headphones", "music.note", "waveform", "music.mic", "guitars.fill", "pianokeys", "radio.fill"])
    ]
    static let icons = iconSections.flatMap(\.icons)

    var summary: String {
        sounds.map(\.sound.name).joined(separator: " · ")
    }
}

/// Saved presets, persisted in UserDefaults.
final class PresetStore: ObservableObject {
    @Published private var all: [Preset] {
        didSet { persist() }
    }

    /// Presets available in the picker
    var presets: [Preset] { all.filter { $0.archivedAt == nil } }
    /// Archived presets, most recently archived first
    var archived: [Preset] {
        all.filter { $0.archivedAt != nil }.sorted { $0.archivedAt! > $1.archivedAt! }
    }

    private let key = "presets"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([Preset].self, from: data) {
            all = saved
        } else {
            all = Self.starters
        }
    }

    @discardableResult
    func add(name: String, volumes: [String: Float]) -> Preset {
        let preset = Preset(name: name, volumes: volumes)
        all.append(preset)
        return preset
    }

    /// Stores the preset's new mix; edits to a playing preset apply right away.
    func update(_ preset: Preset, volumes: [String: Float]) {
        guard let index = all.firstIndex(where: { $0.id == preset.id }), all[index].volumes != volumes else { return }
        all[index].volumes = volumes
    }

    func rename(_ preset: Preset, to name: String) {
        guard let index = all.firstIndex(where: { $0.id == preset.id }) else { return }
        all[index].name = name
    }

    func setIcon(_ icon: String, for preset: Preset) {
        guard let index = all.firstIndex(where: { $0.id == preset.id }) else { return }
        all[index].icon = icon
    }

    func archive(_ preset: Preset) {
        setArchived(preset, at: .now)
    }

    func restore(_ preset: Preset) {
        setArchived(preset, at: nil)
    }

    /// Removes the preset for good.
    func delete(_ preset: Preset) {
        all.removeAll { $0.id == preset.id }
    }

    private func setArchived(_ preset: Preset, at date: Date?) {
        guard let index = all.firstIndex(where: { $0.id == preset.id }) else { return }
        all[index].archivedAt = date
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(all) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static let starters = [
        Preset(name: "Summer forest", icon: "tree.fill", volumes: ["nature.waterfall": 0.6, "nature.ocean": 0.4, "noise.brown": 0.3]),
        Preset(name: "Chill rain", icon: "cloud.rain.fill", volumes: ["rain.window": 1.0, "noise.brown": 0.5]),
        Preset(name: "Night train", icon: "tram.fill", volumes: ["urban.train": 0.8, "rain.window": 0.5])
    ]
}
