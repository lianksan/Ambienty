import Foundation
import SwiftUI

/// Where a sound's audio comes from.
enum SoundSource: Equatable {
    /// Looping file in the bundle
    case file(String)
    /// Synthesised in real time
    case generated(Signal)
    /// Listed in the catalogue, audio not there yet
    case unavailable
}

struct Sound: Identifiable, Equatable, Hashable {
    /// Stable across launches ("nature.river"); presets store it
    let id: String
    let name: String
    let icon: String?
    let source: SoundSource
    /// Colour of the visual for this sound
    let tint: Color
    /// Variations a tap cycles through while the sound plays; 0 means none
    var stages = 0

    var isAvailable: Bool { source != .unavailable }

    static func == (lhs: Sound, rhs: Sound) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct SoundGroup: Identifiable {
    let id: String
    let title: String
    let icon: String?
    /// Short hint under the title
    var subtitle: String? = nil
    /// Only one sound of the group plays at a time (shown as squarer chips)
    var isExclusive = false
    /// Laid out as one scrolling row instead of wrapping lines
    var scrollsHorizontally = false
    let sounds: [Sound]
}

/// Groups shown together; the sheet draws a divider between categories.
struct SoundCategory: Identifiable {
    let id: String
    let groups: [SoundGroup]
}
