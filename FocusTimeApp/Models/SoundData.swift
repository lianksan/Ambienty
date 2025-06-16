import Foundation

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Natural", sounds: [
        Sound(name: "Forest", icon: "tree.fill", background: "Backgrounds/forest", fileName: "forest.mp3"),
        Sound(name: "Rain", icon: "cloud.rain.fill", background: "Backgrounds/rain", fileName: "rain.mp3"),
        Sound(name: "Sea", icon: "water.waves", background: "Backgrounds/sea", fileName: "sea.mp3"),
        Sound(name: "Fire", icon: "flame.fill", background: "Backgrounds/fire", fileName: "fire.wav"),
        Sound(name: "Waterfall", icon: "drop.fill", background: "Backgrounds/waterfall", fileName: "waterfall.wav")
    ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
