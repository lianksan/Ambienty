import Foundation
import SwiftUI

private func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

/// Looping sound from a bundled file.
private func file(_ group: String, _ name: String, _ fileName: String, icon: String? = nil, tint: Color, id: String? = nil) -> Sound {
    Sound(id: id ?? "\(group).\(name.lowercased().replacingOccurrences(of: " ", with: "-"))",
          name: name, icon: icon, source: .file(fileName), tint: tint)
}

private let frequencies: [Double] = [100, 200, 300, 396, 417, 432, 528, 639, 741, 852]
private let brainwaves: [(String, Double)] = [("Delta", 2), ("Theta", 6), ("Alpha", 10), ("Beta", 20), ("Gamma", 40)]

private let catalogue: [SoundCategory] = [
    SoundCategory(id: "tonal", groups: [
        SoundGroup(id: "hz", title: "Frequency-based (Hz)", icon: "waveform.path",
                   subtitle: "Low are better for rest, high – for focus", isExclusive: true, scrollsHorizontally: true,
                   sounds: frequencies.enumerated().map { index, hz in
                       // Low tones violet, high ones teal
                       let t = Double(index) / Double(frequencies.count - 1)
                       return Sound(id: "hz.\(Int(hz))", name: "\(Int(hz))", icon: nil, source: .generated(.tone(hz)),
                                    tint: rgb(0.55 - 0.25 * t, 0.45 + 0.4 * t, 1.0 - 0.15 * t))
                   }),
        SoundGroup(id: "binaural", title: "Binaural Beats", icon: "airpods",
                   subtitle: "Better with headphones", isExclusive: true, scrollsHorizontally: true,
                   sounds: brainwaves.enumerated().map { index, wave in
                       let t = Double(index) / Double(brainwaves.count - 1)
                       return Sound(id: "binaural.\(wave.0.lowercased())", name: wave.0, icon: nil,
                                    source: .generated(.binaural(carrier: 200, beat: wave.1)),
                                    tint: rgb(0.45 + 0.5 * t, 0.42, 1.0 - 0.3 * t))
                   }),
        SoundGroup(id: "noise", title: "Colored noise", icon: "wave.3.right", isExclusive: true, sounds: [
            Sound(id: "noise.white", name: "White", icon: nil, source: .generated(.noise(.white)), tint: rgb(0.95, 0.94, 0.90)),
            Sound(id: "noise.brown", name: "Brown", icon: nil, source: .generated(.noise(.brown)), tint: rgb(0.86, 0.62, 0.40)),
            Sound(id: "noise.gray", name: "Gray", icon: nil, source: .generated(.noise(.gray)), tint: rgb(0.70, 0.73, 0.78))
        ])
    ]),
    SoundCategory(id: "ambient", groups: [
        SoundGroup(id: "nature", title: "Nature", icon: nil, sounds: [
            file("nature", "Waterfall", "waterfall.wav", icon: "drop.fill", tint: rgb(0.50, 0.86, 1.00)),
            file("nature", "Ocean", "ocean.wav", icon: "water.waves", tint: rgb(0.28, 0.80, 0.84)),
            file("nature", "Waves", "waves.mp3", icon: "water.waves", tint: rgb(0.30, 0.66, 0.90)),
            file("nature", "River", "river.mp3", icon: "water.waves", tint: rgb(0.35, 0.75, 0.90)),
            file("nature", "Droplets", "droplets.mp3", icon: "drop.fill", tint: rgb(0.45, 0.70, 0.95)),
            file("nature", "Wind", "wind.mp3", icon: "wind", tint: rgb(0.78, 0.86, 0.90)),
            file("nature", "Howling wind", "howling-wind.mp3", icon: "wind", tint: rgb(0.66, 0.74, 0.86)),
            file("nature", "Wind in trees", "wind-in-trees.mp3", icon: "tree.fill", tint: rgb(0.55, 0.80, 0.55)),
            file("nature", "Jungle", "jungle.mp3", icon: "bird.fill", tint: rgb(0.40, 0.82, 0.45)),
            file("nature", "Campfire", "campfire.mp3", icon: "flame.fill", tint: rgb(1.00, 0.55, 0.25)),
            file("nature", "Snow steps", "walk-in-snow.mp3", icon: "snowflake", tint: rgb(0.88, 0.92, 1.00)),
            file("nature", "Gravel steps", "walk-on-gravel.mp3", icon: "figure.walk", tint: rgb(0.75, 0.70, 0.62)),
            file("nature", "Leaf steps", "walk-on-leaves.mp3", icon: "leaf.fill", tint: rgb(0.90, 0.62, 0.30))
        ]),
        SoundGroup(id: "rain", title: "Rain", icon: "cloud.rain.fill", sounds: [
            file("rain", "Light", "light-rain.mp3", tint: rgb(0.60, 0.78, 0.98)),
            file("rain", "Heavy", "heavy-rain.mp3", tint: rgb(0.40, 0.55, 0.85)),
            file("rain", "Window", "rain-on-window.mp3", tint: rgb(0.55, 0.74, 0.96)),
            file("rain", "Leaves", "rain-on-leaves.mp3", tint: rgb(0.45, 0.78, 0.60)),
            file("rain", "Car roof", "rain-on-car-roof.mp3", tint: rgb(0.50, 0.65, 0.85)),
            file("rain", "Tent", "rain-on-tent.mp3", tint: rgb(0.65, 0.75, 0.90)),
            file("rain", "Umbrella", "rain-on-umbrella.mp3", tint: rgb(0.60, 0.70, 0.95)),
            file("rain", "Thunder", "thunder.mp3", icon: "bolt.fill", tint: rgb(0.80, 0.78, 1.00))
        ]),
        SoundGroup(id: "transport", title: "Transport", icon: nil, sounds: [
            file("transport", "Train", "train.mp3", icon: "train.side.front.car", tint: rgb(0.92, 0.74, 0.48)),
            file("transport", "Inside a train", "inside-a-train.mp3", icon: "tram.fill", tint: rgb(0.85, 0.66, 0.45)),
            file("transport", "Airplane", "airplane.mp3", icon: "airplane", tint: rgb(0.72, 0.82, 0.95)),
            file("transport", "Sailboat", "sailboat.mp3", icon: "sailboat.fill", tint: rgb(0.40, 0.70, 0.90)),
            file("transport", "Rowing boat", "rowing-boat.mp3", icon: "oar.2.crossed", tint: rgb(0.50, 0.75, 0.80)),
            file("transport", "Submarine", "submarine.mp3", icon: "water.waves.and.arrow.down", tint: rgb(0.25, 0.45, 0.70))
        ]),
        SoundGroup(id: "urban", title: "Urban life", icon: nil, sounds: [
            file("urban", "Station", "train.wav", icon: "train.side.front.car", tint: rgb(0.92, 0.74, 0.48), id: "urban.train"),
            file("urban", "Library", "library.wav", icon: "books.vertical.fill", tint: rgb(0.96, 0.82, 0.56)),
            file("urban", "Office", "office.wav", icon: "desktopcomputer", tint: rgb(0.74, 0.80, 0.92))
        ]),
        SoundGroup(id: "things", title: "Things", icon: nil, sounds: [
            file("things", "Clock", "clock.mp3", icon: "clock.fill", tint: rgb(0.90, 0.85, 0.75)),
            file("things", "Keyboard", "keyboard.mp3", icon: "keyboard.fill", tint: rgb(0.75, 0.80, 0.90)),
            file("things", "Typewriter", "typewriter.mp3", icon: "doc.text.fill", tint: rgb(0.85, 0.78, 0.65)),
            file("things", "Paper", "paper.mp3", icon: "doc.fill", tint: rgb(0.95, 0.92, 0.85)),
            file("things", "Ceiling fan", "ceiling-fan.mp3", icon: "fanblades.fill", tint: rgb(0.75, 0.85, 0.95)),
            file("things", "Dryer", "dryer.mp3", icon: "dryer.fill", tint: rgb(0.80, 0.80, 0.85)),
            file("things", "Washing machine", "washing-machine.mp3", icon: "washer.fill", tint: rgb(0.60, 0.80, 0.95)),
            file("things", "Boiling water", "boiling-water.mp3", icon: "cup.and.saucer.fill", tint: rgb(0.95, 0.70, 0.55)),
            file("things", "Bubbles", "bubbles.mp3", icon: "bubbles.and.sparkles.fill", tint: rgb(0.55, 0.85, 0.95)),
            file("things", "Wind chimes", "wind-chimes.mp3", icon: "bell.fill", tint: rgb(1.00, 0.85, 0.55)),
            file("things", "Singing bowl", "singing-bowl.mp3", icon: "circle.circle.fill", tint: rgb(0.95, 0.75, 0.40)),
            file("things", "Vinyl", "vinyl-effect.mp3", icon: "record.circle.fill", tint: rgb(0.80, 0.60, 0.95)),
            file("things", "Radio", "tuning-radio.mp3", icon: "radio.fill", tint: rgb(0.85, 0.65, 0.60)),
            file("things", "Morse code", "morse-code.mp3", icon: "dot.radiowaves.left.and.right", tint: rgb(0.70, 0.90, 0.70)),
            file("things", "Slide projector", "slide-projector.mp3", icon: "photo.fill", tint: rgb(0.90, 0.80, 0.60)),
            file("things", "Wipers", "windshield-wipers.mp3", icon: "windshield.front.and.wiper", tint: rgb(0.60, 0.75, 0.90))
        ])
    ])
]

/// The catalogue as listed above, minus file sounds whose file isn't in the app, and groups left empty
let soundCategories: [SoundCategory] = catalogue.compactMap { category in
    let groups = category.groups.compactMap { group -> SoundGroup? in
        let sounds = group.sounds.filter { sound in
            guard case .file(let fileName) = sound.source else { return true }
            return Bundle.main.url(forResource: fileName, withExtension: nil) != nil
        }
        return sounds.isEmpty ? nil : SoundGroup(id: group.id, title: group.title, icon: group.icon,
                                                 subtitle: group.subtitle,
                                                 isExclusive: group.isExclusive,
                                                 scrollsHorizontally: group.scrollsHorizontally, sounds: sounds)
    }
    return groups.isEmpty ? nil : SoundCategory(id: category.id, groups: groups)
}

let allGroups: [SoundGroup] = soundCategories.flatMap(\.groups)
let allSounds: [Sound] = allGroups.flatMap(\.sounds)

func category(of group: SoundGroup) -> SoundCategory? {
    soundCategories.first { $0.groups.contains { $0.id == group.id } }
}

func group(of sound: Sound) -> SoundGroup? {
    allGroups.first { $0.sounds.contains(sound) }
}
