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
            let p = try AVAudioPlayer(contentsOf: url)
            p.prepareToPlay()
            players[sfx] = p
            return p
        } catch {
            print("Failed to init audio player for \(sfx):", error)
            return nil
        }
    }

    func play(_ sfx: ButtonSFX) {
        guard let p = player(for: sfx) else { return }
        p.currentTime = 0
        p.play()
    }

    func vibrate() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }
}
