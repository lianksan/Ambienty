import Foundation
import SwiftUI

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Monotonous Noises", sounds: [
        Sound(name: "Brown", icon: nil, background: "brown.png", fileName: "brown.wav", circleColor: .brown),
        Sound(name: "White", icon: nil, background: "white.png", fileName: "white.wav", circleColor: .white),
        Sound(name: "Gray", icon: nil, background: "gray.png", fileName: "gray.wav", circleColor: .gray),
        Sound(name: "Blue", icon: nil, background: "blue.png", fileName: "blue.wav", circleColor: .blue),
        Sound(name: "Pink", icon: nil, background: "pink.png", fileName: "pink.wav", circleColor: .pink)
        ]),
    SoundGroup(title: "Natural Sounds", sounds: [
        Sound(name: "Campfire", icon: "flame.fill", background: "campfire.png", fileName: "campfire.wav", circleColor: nil),
        Sound(name: "Rain", icon: "cloud.bolt.rain.fill", background: "rain.png", fileName: "rain.wav", circleColor: nil),
        Sound(name: "Sea", icon: "water.waves", background: "ocean.png", fileName: "ocean.mp3", circleColor: nil),
        Sound(name: "Waterfall", icon: "drop.fill", background: "waterfall.png", fileName: "waterfall.wav", circleColor: nil)
        ]),
    SoundGroup(title: "Urban Sounds", sounds: [
        Sound(name: "Train", icon: "train.side.front.car", background: "train.png", fileName: "train.mp3", circleColor: nil),
        Sound(name: "Coffee", icon: "cup.and.saucer.fill", background: "coffee.png", fileName: "coffee.mp3", circleColor: nil),
        Sound(name: "Library", icon: "books.vertical.fill", background: "library.png", fileName: "library.mp3", circleColor: nil),
        Sound(name: "Office", icon: "desktopcomputer", background: "office.png", fileName: "office.mp3", circleColor: nil)
        ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
