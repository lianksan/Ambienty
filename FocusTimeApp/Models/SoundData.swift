import Foundation
import SwiftUI

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Natural Sounds", sounds: [
        Sound(name: "Fire", icon: "flame.fill", background: "fire.png", fileName: "campfire.mp3", circleColor: nil),
        Sound(name: "Rain", icon: "cloud.rain.fill", background: "rain.png", fileName: "rain.mp3", circleColor: nil),
        Sound(name: "Thunder", icon: "cloud.bolt.rain.fill", background: "rain.png", fileName: "thunder.wav", circleColor: nil),
        Sound(name: "Birds", icon: "bird.fill", background: "forest.png", fileName: "birds.mp3", circleColor: nil),
        Sound(name: "Lake", icon: "tree.fill", background: "waterfall.png", fileName: "insects.mp3", circleColor: nil),
        Sound(name: "Ocean", icon: "water.waves", background: "sea.png", fileName: "waves.mp3", circleColor: nil)
        ]),
    SoundGroup(title: "Monotonous Noises", sounds: [
        Sound(name: "White", icon: nil, background: "tbd.png", fileName: "noise_white.wav", circleColor: .white),
        Sound(name: "Brown", icon: nil, background: "tbd.png", fileName: "noise_brown.wav", circleColor: .brown),
        Sound(name: "Blue", icon: nil, background: "tbd.png", fileName: "noise_blue.wav", circleColor: .blue),
        Sound(name: "Violet", icon: nil, background: "noise_pink.mp4", fileName: "noise_violet.wav", circleColor: .purple),
        Sound(name: "Gray", icon: nil, background: "forest.png", fileName: "noise_gray.wav", circleColor: .gray)
        ]),
    SoundGroup(title: "Urban Sounds", sounds: [
        Sound(name: "Train", icon: "train.side.front.car", background: "train.mp4", fileName: "train.flac", circleColor: nil),
        Sound(name: "Coffee", icon: "cup.and.saucer.fill", background: "coffee.mp4", fileName: "coffee.wav", circleColor: nil),
        Sound(name: "Library", icon: "books.vertical.fill", background: "library.mp4", fileName: "library.mp3", circleColor: nil),
        Sound(name: "Office", icon: "desktopcomputer", background: "office.mp4", fileName: "keyboard.aiff", circleColor: nil)
        ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
