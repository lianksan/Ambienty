import Foundation
import SwiftUI

private func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

/// Sound with no audio yet, listed so the catalogue is complete.
private func soon(_ group: String, _ name: String, icon: String? = nil, tint: Color, stages: Int = 0) -> Sound {
    Sound(id: "\(group).\(name.lowercased())", name: name, icon: icon, source: .unavailable, tint: tint, stages: stages)
}

private let frequencies: [Double] = [100, 200, 300, 396, 417, 432, 528, 639, 741, 852]
private let brainwaves: [(String, Double)] = [("Delta", 2), ("Theta", 6), ("Alpha", 10), ("Beta", 20), ("Gamma", 40)]

let soundCategories: [SoundCategory] = [
    SoundCategory(id: "tonal", groups: [
        SoundGroup(id: "hz", title: "Frequency-based (Hz)", icon: "waveform.path", isExclusive: true, scrollsHorizontally: true,
                   sounds: frequencies.enumerated().map { index, hz in
                       // Low tones violet, high ones teal
                       let t = Double(index) / Double(frequencies.count - 1)
                       return Sound(id: "hz.\(Int(hz))", name: "\(Int(hz))", icon: nil, source: .generated(.tone(hz)),
                                    tint: rgb(0.55 - 0.25 * t, 0.45 + 0.4 * t, 1.0 - 0.15 * t))
                   }),
        SoundGroup(id: "binaural", title: "Binaural Beats", icon: "airpods", isExclusive: true, scrollsHorizontally: true,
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
            soon("nature", "Underwater", icon: "drop.fill", tint: rgb(0.20, 0.55, 0.85)),
            Sound(id: "nature.waterfall", name: "Waterfall", icon: "drop.fill", source: .file("waterfall.wav"), tint: rgb(0.50, 0.86, 1.00)),
            soon("nature", "River", icon: "water.waves", tint: rgb(0.35, 0.75, 0.90), stages: 3),
            Sound(id: "nature.ocean", name: "Ocean", icon: "water.waves", source: .file("ocean.wav"), tint: rgb(0.28, 0.80, 0.84)),
            soon("nature", "Wind", icon: "wind", tint: rgb(0.78, 0.86, 0.90), stages: 3),
            soon("nature", "Birds", icon: "bird.fill", tint: rgb(0.62, 0.86, 0.45)),
            soon("nature", "Glimmers", icon: "sparkles", tint: rgb(1.00, 0.85, 0.50))
        ]),
        SoundGroup(id: "rain", title: "Rain", icon: "cloud.rain.fill", sounds: [
            Sound(id: "rain.window", name: "Window", icon: nil, source: .file("rain.wav"), tint: rgb(0.55, 0.74, 0.96)),
            soon("rain", "Roof", tint: rgb(0.50, 0.65, 0.85), stages: 3),
            soon("rain", "Leafs", tint: rgb(0.45, 0.78, 0.60)),
            soon("rain", "Ground", tint: rgb(0.55, 0.60, 0.70)),
            soon("rain", "Tent", tint: rgb(0.65, 0.75, 0.90), stages: 3),
            soon("rain", "Umbrella", tint: rgb(0.60, 0.70, 0.95))
        ]),
        SoundGroup(id: "urban", title: "Urban life", icon: nil, sounds: [
            soon("urban", "Engine", icon: "engine.combustion.fill", tint: rgb(0.90, 0.60, 0.40), stages: 2),
            soon("urban", "Fan", icon: "fanblades.fill", tint: rgb(0.75, 0.85, 0.95)),
            Sound(id: "urban.train", name: "Train", icon: "train.side.front.car", source: .file("train.wav"), tint: rgb(0.92, 0.74, 0.48)),
            Sound(id: "urban.library", name: "Library", icon: "books.vertical.fill", source: .file("library.wav"), tint: rgb(0.96, 0.82, 0.56)),
            Sound(id: "urban.office", name: "Office", icon: "desktopcomputer", source: .file("office.wav"), tint: rgb(0.74, 0.80, 0.92)),
            soon("urban", "City", icon: "building.2.fill", tint: rgb(0.85, 0.70, 0.55))
        ])
    ]),
    SoundCategory(id: "meditation", groups: [
        SoundGroup(id: "bowls", title: "Singing bowls", icon: "waveform.path", isExclusive: true, scrollsHorizontally: true,
                   sounds: ["Tibetan", "Himalayan", "Naga", "Jambati"].map { soon("bowls", $0, tint: rgb(0.95, 0.75, 0.40)) }),
        SoundGroup(id: "bells", title: "Tibetan bells", icon: "bell.fill", isExclusive: true, scrollsHorizontally: true,
                   sounds: ["Tingsha", "Ghanta", "Vajra bell", "Drilbu"].map { soon("bells", $0, tint: rgb(1.00, 0.85, 0.55)) })
    ]),
    SoundCategory(id: "music", groups: [
        SoundGroup(id: "melodies", title: "Melodies", icon: "music.quarternote.3", isExclusive: true,
                   sounds: ["Sun", "Flow", "Drift", "Space", "Ember"].map { soon("melodies", $0, tint: rgb(0.80, 0.60, 0.95)) })
    ])
]

let allGroups: [SoundGroup] = soundCategories.flatMap(\.groups)
let allSounds: [Sound] = allGroups.flatMap(\.sounds)

func category(of group: SoundGroup) -> SoundCategory? {
    soundCategories.first { $0.groups.contains { $0.id == group.id } }
}

func group(of sound: Sound) -> SoundGroup? {
    allGroups.first { $0.sounds.contains(sound) }
}
