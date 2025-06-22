import Foundation
import AVFoundation
import SwiftUI

final class SoundPlayer: ObservableObject {
    @Published private(set) var currentSound: Sound?
    private var audioPlayer: AVAudioPlayer?
    private let sounds: [Sound]

    init(sounds: [Sound]) {
        self.sounds = sounds
        activateAudioSession()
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
        if audioPlayer?.isPlaying == false {
            activateAudioSession()
            audioPlayer?.play()
        }
    }

    private func activateAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Failed to set audio session: \(error)")
        }
    }

}
