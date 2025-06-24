import Foundation
import SwiftUI

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Monotonous Noises", sounds: [
        Sound(name: "Brown", icon: nil, background: "noise_brown.png", fileName: "noise_brown.mp3", circleColor: .brown),
        Sound(name: "White", icon: nil, background: "noise_white.png", fileName: "noise_white.mp3", circleColor: .white),
        Sound(name: "Gray", icon: nil, background: "noise_gray.png", fileName: "noise_gray.mp3", circleColor: .blue),
//        Sound(name: "Velvet", icon: nil, background: "noise_velvet.png", fileName: "noise_velvet.mp3", circleColor: .red),
        Sound(name: "Blue", icon: nil, background: "noise_blue.png", fileName: "noise_blue.mp3", circleColor: .blue),
        Sound(name: "Pink", icon: nil, background: "noise_pink.png", fileName: "noise_pink.mp3", circleColor: .pink),
        Sound(name: "Purple", icon: nil, background: "noise_purple.png", fileName: "noise_purple.mp3", circleColor: .purple)
        ]),
    SoundGroup(title: "Natural Sounds", sounds: [
        Sound(name: "Campfire", icon: "flame.fill", background: "campfire.png", fileName: "campfire.flac", circleColor: nil),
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
