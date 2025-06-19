import Foundation


let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Natural Sounds", sounds: [
        Sound(name: "Fire", icon: "flame.fill", background: "Backgrounds/fire", fileName: "campfire.mp3"),
        Sound(name: "Rain", icon: "cloud.rain.fill", background: "Backgrounds/rain", fileName: "rain.mp3"),
        Sound(name: "Thunder", icon: "cloud.bolt.rain.fill", background: "Backgrounds/rain", fileName: "thunder.wav"),
        Sound(name: "Birds", icon: "bird.fill", background: "Backgrounds/forest", fileName: "birds.mp3"),
        Sound(name: "Lake", icon: "tree.fill", background: "Backgrounds/waterfall", fileName: "insects.mp3"),
        Sound(name: "Ocean", icon: "water.waves", background: "Backgrounds/sea", fileName: "waves.mp3"),
        ]),
    SoundGroup(title: "Monotonous Noise", sounds: [
        Sound(name: "White", icon: "1.circle.fill", background: "Backgrounds/waterfall", fileName: "white_noise.m4a"),
        Sound(name: "Pink", icon: "2.circle.fill", background: "Backgrounds/fire", fileName: "pink_noise.m4a"),
        Sound(name: "Brown", icon: "3.circle.fill", background: "Backgrounds/forest", fileName: "brown_noise.mp3")
        ]),
    SoundGroup(title: "Urban Sounds", sounds: [
        Sound(name: "Train", icon: "train.side.front.car", background: "Backgrounds/train.mp4", fileName: "train.flac"),
        Sound(name: "Coffee", icon: "cup.and.saucer.fill", background: "Backgrounds/coffee.mp4", fileName: "coffee.wav"),
        Sound(name: "Library", icon: "books.vertical.fill", background: "Backgrounds/library.mp4", fileName: "library.mp3"),
        Sound(name: "Office", icon: "desktopcomputer", background: "Backgrounds/office.mp4", fileName: "keyboard.aiff")
        ]),
    SoundGroup(title: "Melodies", sounds: [
        Sound(name: "One", icon: "music.quarternote.3", background: "Backgrounds/waterfall", fileName: "melody_1.wav"),
        Sound(name: "Two", icon: "music.quarternote.3", background: "Backgrounds/fire", fileName: "melody_2.wav"),
        Sound(name: "Three", icon: "music.quarternote.3", background: "Backgrounds/forest", fileName: "melody_3.mp3")
        ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
