import Foundation
import AVFoundation
import UIKit

enum ButtonSFX: String {
    case mute = "button-mute"
    case unmute = "button-unmute"
    case popup = "popup"
    case click = "click"

    var fileName: String { rawValue + ".wav" }
}

final class ButtonFeedback {
    static let shared = ButtonFeedback()
    private var players: [ButtonSFX: AVAudioPlayer] = [:]

    private func player(for sfx: ButtonSFX) -> AVAudioPlayer? {
        if let p = players[sfx] { return p }
        guard let url = Bundle.main.url(forResource: sfx.rawValue,
                                        withExtension: "wav",
                                        subdirectory: "Sounds") else { return nil }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            players[sfx] = player
            return player
        } catch {
            print("Failed to load sfx \(sfx): \(error)")
            return nil
        }
    }

    func play(_ sfx: ButtonSFX) {
        guard let player = player(for: sfx) else { return }
        player.stop()
        player.currentTime = 0
        player.play()
    }

    func vibrate() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }
}
