import Foundation
import AVFoundation
import SwiftUI

final class SoundPlayer: ObservableObject {
    @Published private(set) var currentSound: Sound?
    @Published var isPaused: Bool = false
    private var audioPlayer: AVAudioPlayer?
    private let sounds: [Sound]

    init(sounds: [Sound]) {
        self.sounds = sounds
    }

    func playRandom() {
        guard !sounds.isEmpty else { return }
        let random = sounds.randomElement()!
        play(sound: random)
    }

    func play(sound: Sound) {
        if currentSound == sound { return }
        currentSound = sound
        isPaused = false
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

    func togglePause() {
        if isPaused {
            resume()
        } else {
            pause()
        }
    }

    func pause() {
        audioPlayer?.pause()
        isPaused = true
    }

    func resume() {
        audioPlayer?.play()
        isPaused = false
    }

}
