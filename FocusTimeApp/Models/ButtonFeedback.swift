import Foundation
import AudioToolbox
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
    private var soundIDs: [ButtonSFX: SystemSoundID] = [:]

    private func soundID(for sfx: ButtonSFX) -> SystemSoundID? {
        if let id = soundIDs[sfx] { return id }
        guard let url = Bundle.main.url(forResource: sfx.rawValue,
                                        withExtension: "wav",
                                        subdirectory: "Sounds") else { return nil }
        var id: SystemSoundID = 0
        let status = AudioServicesCreateSystemSoundID(url as CFURL, &id)
        if status == kAudioServicesNoError {
            soundIDs[sfx] = id
            return id
        } else {
            print("Failed to create system sound for \(sfx): status \(status)")
            return nil
        }
    }

    func play(_ sfx: ButtonSFX) {
        guard let id = soundID(for: sfx) else { return }
        AudioServicesPlaySystemSound(id)
    }

    func vibrate() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }
}
