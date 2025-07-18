import Foundation
import SwiftUI

struct Sound: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let icon: String?
    let background: String
    let fileName: String
    let circleColor: Color?
    /// Tag used for Apple On-Demand Resources. `nil` means the resource is bundled.
    let odrTag: String?
}

struct SoundGroup: Identifiable {
    let id = UUID()
    let title: String
    let sounds: [Sound]
}
