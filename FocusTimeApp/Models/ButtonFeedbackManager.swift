import Foundation
import AVFoundation
import UIKit

final class ButtonFeedbackManager: NSObject, AVAudioPlayerDelegate {
    static let shared = ButtonFeedbackManager()

    private var players: [AVAudioPlayer] = []

    func play() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        guard let url = Bundle.main.url(forResource: "click", withExtension: "wav") else {
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            players.append(player)
            player.play()
        } catch {
            print("Failed to play click sound: \(error)")
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        players.removeAll { $0 === player }
    }
}
