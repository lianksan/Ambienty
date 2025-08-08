import Foundation
import AVFoundation
import SwiftUI
import MediaPlayer

final class SoundPlayer: ObservableObject {
    @Published private(set) var activeSounds: [Sound] = []
    @Published private(set) var isPaused: Bool = true
    @Published private var volumes: [Sound.ID: Float] = [:]
    private var audioPlayers: [Sound.ID: AVAudioPlayer] = [:]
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
            return (state == .bundled || state == .downloaded) && !isPlaying(sound)
        }
        guard let random = available.randomElement() else { return }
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
            guard let self = self else { return .commandFailed }
            if self.isPaused {
                self.resume()
            } else {
                self.pause()
            }
            return .success
        }
        commandCenter.nextTrackCommand.isEnabled = false
        commandCenter.previousTrackCommand.isEnabled = false
        commandCenter.changePlaybackPositionCommand.isEnabled = false
    }

    func play(sound: Sound) {
        if isPlaying(sound) { return }
        resourceManager.requestResources(for: sound) { [weak self] success in
            guard success, let self = self else { return }
            self.startPlaying(sound: sound)
        }
    }

    func toggle(_ sound: Sound) {
        let wasPaused = isPaused
        if isPlaying(sound) {
            if activeSounds.count > 1 {
                stop(sound)
            }
        } else {
            play(sound: sound)
        }
        if wasPaused {
            resume()
        }
    }

    private func startPlaying(sound: Sound) {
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
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = volumes[sound.id] ?? 1.0
            player.play()
            audioPlayers[sound.id] = player
            activeSounds.append(sound)
            isPaused = false
            updateNowPlayingInfo(paused: false)
        } catch {
            print("Failed to play sound: \(error)")
        }
    }

    func pause() {
        for player in audioPlayers.values {
            player.pause()
        }
        isPaused = true
        updateNowPlayingInfo(paused: true)
    }

    func resume() {
        for player in audioPlayers.values {
            player.play()
        }
        isPaused = false
        updateNowPlayingInfo(paused: false)
    }

    func volume(for sound: Sound) -> Float {
        volumes[sound.id] ?? 1.0
    }

    func setVolume(_ volume: Float, for sound: Sound) {
        volumes[sound.id] = volume
        if let player = audioPlayers[sound.id] {
            player.volume = volume
        }
    }

    func stop(_ sound: Sound) {
        audioPlayers[sound.id]?.stop()
        audioPlayers[sound.id] = nil
        activeSounds.removeAll { $0.id == sound.id }
        if activeSounds.isEmpty {
            isPaused = true
        }
        updateNowPlayingInfo(paused: isPaused)
    }

    func isPlaying(_ sound: Sound) -> Bool {
        audioPlayers[sound.id] != nil
    }

    private func updateNowPlayingInfo(paused: Bool) {
        guard !activeSounds.isEmpty else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        let title: String
        let bgName: String
        if activeSounds.count > 2 {
            title = "Mixed"
            bgName = "mixed_bg.png"
        } else if activeSounds.count == 1 {
            title = activeSounds[0].name
            bgName = activeSounds[0].background
        } else {
            title = activeSounds.map { $0.name }.joined(separator: "\n+\n")
            bgName = activeSounds[0].background
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: "MonoNoise",
            MPNowPlayingInfoPropertyPlaybackRate: paused ? 0 : 1
        ]
        if let image = loadBackgroundImage(named: bgName) {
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
