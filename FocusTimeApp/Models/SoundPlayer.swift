import Foundation
import AVFoundation
import SwiftUI
import MediaPlayer

final class SoundPlayer: ObservableObject {
    @Published private(set) var currentSound: Sound?
    @Published private(set) var isPaused: Bool = true
    @Published private var volumes: [Sound.ID: Float] = [:]
    private var audioPlayer: AVAudioPlayer?
    private let sounds: [Sound]
    private let resourceManager: OnDemandResourceManager
    private let commandCenter = MPRemoteCommandCenter.shared()

    init(sounds: [Sound], resourceManager: OnDemandResourceManager) {
        self.sounds = sounds
        self.resourceManager = resourceManager
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            setupRemoteCommands()
        } catch {
            print("Failed to set audio session: \(error)")
        }
    }

    func playRandom() {
        let available = sounds.filter { sound in
            let state = resourceManager.state(for: sound)
            return state == .bundled || state == .downloaded
        }
        guard !available.isEmpty else { return }
        if available.count == 1 {
            play(sound: available[0])
            return
        }
        var random = available.randomElement()!
        while available.count > 1 && random == currentSound {
            random = available.randomElement()!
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
        commandCenter.nextTrackCommand.isEnabled = false
        commandCenter.previousTrackCommand.isEnabled = false
        commandCenter.changePlaybackPositionCommand.isEnabled = false
    }

    func play(sound: Sound) {
        if currentSound == sound { return }
        resourceManager.requestResources(for: sound) { [weak self] success in
            guard success, let self = self else { return }
            self.startPlaying(sound: sound)
        }
    }

    private func startPlaying(sound: Sound) {
        currentSound = sound
        let base = (sound.fileName as NSString).deletingPathExtension
        let ext = (sound.fileName as NSString).pathExtension
        let candidates: [URL?] = [
            Bundle.main.url(forResource: base, withExtension: ext),
            Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "Sounds"),
            Bundle.main.url(forResource: "Sounds/" + base, withExtension: ext)
        ]
        guard let url = candidates.compactMap({ $0 }).first else {
            print("Sound file \(sound.fileName) not found")
            return
        }
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.volume = volumes[sound.id] ?? 1.0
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

    func volume(for sound: Sound) -> Float {
        volumes[sound.id] ?? 1.0
    }

    func setVolume(_ volume: Float, for sound: Sound) {
        volumes[sound.id] = volume
        if currentSound == sound {
            audioPlayer?.volume = volume
        }
    }

    private func updateNowPlayingInfo(paused: Bool) {
        guard let sound = currentSound else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: sound.name,
            MPMediaItemPropertyArtist: "MonoNoise",
            MPNowPlayingInfoPropertyPlaybackRate: paused ? 0 : 1
        ]
        if let image = loadBackgroundImage(named: sound.background) {
            let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func loadBackgroundImage(named fileName: String) -> UIImage? {
        guard !fileName.lowercased().hasSuffix(".mp4") else { return nil }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let path = Bundle.main.path(forResource: base, ofType: ext, inDirectory: "Backgrounds"),
           let img = UIImage(contentsOfFile: path) {
            return img
        }
        if let path = Bundle.main.path(forResource: base, ofType: ext),
           let img = UIImage(contentsOfFile: path) {
            return img
        }
        if let path = Bundle.main.path(forResource: "Backgrounds/" + base, ofType: ext),
           let img = UIImage(contentsOfFile: path) {
            return img
        }
        return UIImage(named: fileName)
    }

}
