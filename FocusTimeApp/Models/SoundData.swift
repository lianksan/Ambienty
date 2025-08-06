import Foundation
import SwiftUI

let appSoundGroups: [SoundGroup] = [
    SoundGroup(title: "Nature Sounds", sounds: [
        Sound(name: "Campfire", icon: "flame.fill", background: "campfire.png", fileName: "campfire.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Rain", icon: "cloud.bolt.rain.fill", background: "rain.png", fileName: "rain.wav", circleColor: nil, odrTag: nil),
        Sound(name: "Ocean", icon: "water.waves", background: "ocean.png", fileName: "ocean.wav", circleColor: nil, odrTag: "ocean"),
        Sound(name: "Waterfall", icon: "drop.fill", background: "waterfall.png", fileName: "waterfall.wav", circleColor: nil, odrTag: "waterfall")
        ])
]

let allSounds: [Sound] = appSoundGroups.flatMap { $0.sounds }
