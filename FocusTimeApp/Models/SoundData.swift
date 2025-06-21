import Foundation


let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Natural Sounds", sounds: [
        Sound(name: "Fire", icon: "flame.fill", background: "fire.png", fileName: "campfire.mp3"),
        Sound(name: "Rain", icon: "cloud.rain.fill", background: "rain.png", fileName: "rain.mp3"),
        Sound(name: "Thunder", icon: "cloud.bolt.rain.fill", background: "rain.png", fileName: "thunder.wav"),
        Sound(name: "Birds", icon: "bird.fill", background: "forest.png", fileName: "birds.mp3"),
        Sound(name: "Lake", icon: "tree.fill", background: "waterfall.png", fileName: "insects.mp3"),
        Sound(name: "Ocean", icon: "water.waves", background: "sea.png", fileName: "waves.mp3"),
        ]),
    SoundGroup(title: "Monotonous Noises", sounds: [
        Sound(name: "White", icon: "1.circle.fill", background: "tbd.png", fileName: "noise_white.wav"),
        Sound(name: "Brown", icon: "2.circle.fill", background: "tbd.png", fileName: "noise_brown.wav"),
        Sound(name: "Blue", icon: "3.circle.fill", background: "tbd.png", fileName: "noise_blue.wav"),
        Sound(name: "Violet", icon: "1.circle.fill", background: "noise_pink.mp4", fileName: "noise_violet.wav"),
        Sound(name: "Gray", icon: "1.circle.fill", background: "forest.png", fileName: "noise_gray.wav")
        
        ]),
    SoundGroup(title: "Urban Sounds", sounds: [
        Sound(name: "Train", icon: "train.side.front.car", background: "train.mp4", fileName: "train.flac"),
        Sound(name: "Coffee", icon: "cup.and.saucer.fill", background: "coffee.mp4", fileName: "coffee.wav"),
        Sound(name: "Library", icon: "books.vertical.fill", background: "library.mp4", fileName: "library.mp3"),
        Sound(name: "Office", icon: "desktopcomputer", background: "office.mp4", fileName: "keyboard.aiff")
        ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
