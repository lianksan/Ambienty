import Foundation
import AVFoundation
import SwiftUI

final class SoundPlayer: ObservableObject {
    @Published private(set) var currentSound: Sound?
    private var audioPlayer: AVAudioPlayer?
    private let sounds: [Sound]

    init(sounds: [Sound]) {
        self.sounds = sounds
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to set audio session: \(error)")
        }
    }

    func playRandom() {
        guard !sounds.isEmpty else { return }
        if sounds.count == 1 {
            play(sound: sounds[0])
            return
        }
        var random = sounds.randomElement()!
        while random == currentSound {
            random = sounds.randomElement()!
        }
        play(sound: random)
    }

    func play(sound: Sound) {
        if currentSound == sound { return }
        currentSound = sound
        guard let url = Bundle.main.url(forResource: sound.fileName, withExtension: nil) else {
            print("Sound file \(sound.fileName) not found")
            return
        }
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.play()
        } catch {
            print("Failed to play sound: \(error)")
        }
    }

    func pause() {
        audioPlayer?.pause()
    }

    func resume() {
        audioPlayer?.play()
    }

}
