import Foundation
import SwiftUI

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Monotone Noises", sounds: [
        Sound(name: "Brown", icon: nil, background: "brown.png", fileName: "brown.wav", circleColor: .brown, odrTag: nil),
        Sound(name: "White", icon: nil, background: "white.png", fileName: "white.wav", circleColor: .white, odrTag: nil),
        Sound(name: "Gray", icon: nil, background: "gray.png", fileName: "gray.wav", circleColor: .gray, odrTag: "gray"),
        Sound(name: "Blue", icon: nil, background: "blue.png", fileName: "blue.wav", circleColor: .blue, odrTag: "blue"),
        Sound(name: "Pink", icon: nil, background: "pink.png", fileName: "pink.wav", circleColor: .pink, odrTag: "pink")
        ]),
    SoundGroup(title: "Nature Sounds", sounds: [
        Sound(name: "Campfire", icon: "flame.fill", background: "campfire.png", fileName: "campfire.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Rain", icon: "cloud.bolt.rain.fill", background: "rain.png", fileName: "rain.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Ocean", icon: "water.waves", background: "ocean.png", fileName: "ocean.wav", circleColor: nil, odrTag: "ocean"),
        Sound(name: "Waterfall", icon: "drop.fill", background: "waterfall.png", fileName: "waterfall.wav", circleColor: nil, odrTag: "waterfall")
        ]),
    SoundGroup(title: "Urban Sounds", sounds: [
        Sound(name: "Train", icon: "train.side.front.car", background: "train.png", fileName: "train.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Library", icon: "books.vertical.fill", background: "library.png", fileName: "library.wav", circleColor: nil, odrTag: "library"),
        Sound(name: "Office", icon: "desktopcomputer", background: "office.png", fileName: "office.wav", circleColor: nil, odrTag: "office")
        ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
