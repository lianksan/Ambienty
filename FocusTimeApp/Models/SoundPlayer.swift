import Foundation
import AVFoundation
import SwiftUI
import MediaPlayer

final class SoundPlayer: ObservableObject {
    @Published private(set) var currentSound: Sound?
    @Published private(set) var isPaused: Bool = true
    private var audioPlayer: AVAudioPlayer?
    private let sounds: [Sound]
    private let commandCenter = MPRemoteCommandCenter.shared()

    init(sounds: [Sound]) {
        self.sounds = sounds
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            setupRemoteCommands()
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

    private func setupRemoteCommands() {
        commandCenter.playCommand.addTarget { [weak self] _ in
            self?.resume()
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            self?.pause()
            return .success
        }
        commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            if self?.audioPlayer?.isPlaying == true {
                self?.pause()
            } else {
                self?.resume()
            }
            return .success
        }
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            self?.playRandom()
            return .success
        }
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            self?.playRandom()
            return .success
        }
        commandCenter.changePlaybackPositionCommand.isEnabled = false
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
            isPaused = false
            updateNowPlayingInfo(paused: false)
        } catch {
            print("Failed to play sound: \(error)")
        }
    }

    func pause() {
        audioPlayer?.pause()
        isPaused = true
        updateNowPlayingInfo(paused: true)
    }

    func resume() {
        audioPlayer?.play()
        isPaused = false
        updateNowPlayingInfo(paused: false)
    }

    private func updateNowPlayingInfo(paused: Bool) {
        guard let sound = currentSound else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: sound.name,
            MPNowPlayingInfoPropertyPlaybackRate: paused ? 0 : 1
        ]
    }

}
