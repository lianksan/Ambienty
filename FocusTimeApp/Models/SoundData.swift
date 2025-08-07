import Foundation
import SwiftUI

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Monotonous sounds", sounds: [
        Sound(name: "Brown", icon: nil, background: "brown.png", fileName: "brown.wav", circleColor: Color.brown, odrTag: nil),
        Sound(name: "White", icon: nil, background: "white.png", fileName: "white.wav", circleColor: Color.white, odrTag: "white"),
        Sound(name: "Gray", icon: nil, background: "gray.png", fileName: "gray.wav", circleColor: Color.gray, odrTag: "gray")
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
        Sound(name: "Office", icon: "desktopcomputer", background: "office.png", fileName: "office.wav", circleColor: nil, odrTag: "office"),
        Sound(name: "Helicopter", icon: "heart.fill", background: "mixed.png", fileName: "helicopter.wav", circleColor: nil, odrTag: "helicopter")
        ]),
    SoundGroup(title: "Melodies", sounds: [
        Sound(name: "Chhh", icon: "heart.fill", background: "mixed.png", fileName: "ambient1.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Slow", icon: "heart.fill", background: "mixed.png", fileName: "ambient12.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Chhh", icon: "heart.fill", background: "mixed.png", fileName: "handpan.wav", circleColor: nil, odrTag: nil)
    ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
