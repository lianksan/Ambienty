import Foundation

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Natural", sounds: [
        Sound(name: "Forest", icon: "tree", background: "Backgrounds/forest", fileName: "forest.mp3", group: "Natural"),
        Sound(name: "Rain", icon: "cloud.rain", background: "Backgrounds/rain", fileName: "rain.mp3", group: "Natural"),
        Sound(name: "Sea", icon: "drop", background: "Backgrounds/sea", fileName: "sea.mp3", group: "Natural"),
        Sound(name: "Fire", icon: "flame", background: "Backgrounds/fire", fileName: "fire.wav", group: "Natural"),
        Sound(name: "Waterfall", icon: "water.waves", background: "Backgrounds/waterfall", fileName: "waterfall.wav", group: "Natural")
    ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
