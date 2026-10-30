import SwiftUI
import QuartzCore

/// Backgrounds the user can pick in Settings. All are driven by the same audio frame.
enum VisualStyle: String, CaseIterable, Identifiable {
    case sand, waves, mist

    var id: Self { self }

    var title: String {
        switch self {
        case .sand: "Sand"
        case .waves: "Waves"
        case .mist: "Mist"
        }
    }

    var shaderName: String {
        switch self {
        case .sand: "sandField"
        case .waves: "wavesField"
        case .mist: "mistField"
        }
    }

    func shader(_ frame: SandFieldDriver.Frame) -> Shader {
        let t = frame.tints
        return Shader(function: ShaderFunction(library: .default, name: shaderName), arguments: [
            .boundingRect,
            .float(frame.time),
            .float4(frame.modes.x, frame.modes.y, frame.modes.z, frame.modes.w),
            .float4(frame.levels.low, frame.levels.mid, frame.levels.high, frame.levels.loudness),
            .float2(frame.levels.transient, frame.blend),
            .float3(t[0].x, t[0].y, t[0].z),
            .float3(t[1].x, t[1].y, t[1].z),
            .float3(t[2].x, t[2].y, t[2].z),
            .float3(t[3].x, t[3].y, t[3].z),
            .float4(frame.weights.x, frame.weights.y, frame.weights.z, frame.weights.w),
            .float(frame.richness)
        ])
    }
}

/// Full-screen audio-reactive visual, driven by the audio analyzer.
struct SandFieldView: View {
    @ObservedObject var player: SoundPlayer
    var style: VisualStyle = .sand
    @State private var driver = SandFieldDriver()

    var body: some View {
        TimelineView(.animation(minimumInterval: player.isPaused ? 1.0 / 30 : nil)) { context in
            let frame = driver.advance(to: context.date, analyzer: player.analyzer, mix: player.mixLevels())
            Rectangle()
                .colorEffect(style.shader(frame))
        }
        .background(.black)
    }
}

/// Still frame of a background with sample sound colours, for previews.
struct VisualStylePreview: View {
    let style: VisualStyle
    var tints: [Color] = [.init(red: 0.28, green: 0.8, blue: 0.84), .init(red: 1, green: 0.52, blue: 0.22),
                          .init(red: 0.92, green: 0.74, blue: 0.48), .init(red: 0.42, green: 0.62, blue: 1)]

    var body: some View {
        let frame = SandFieldDriver.Frame(
            time: 14,
            modes: SIMD4(3.2, 5.3, 5.3, 7.5),
            blend: 0.4,
            levels: AudioLevels(loudness: 0.5, low: 0.4, mid: 0.35, high: 0.25, centroid: 0.4, transient: 0.1),
            tints: tints.map(\.rgb),
            weights: SIMD4(1, 0.9, 0.6, 0),
            richness: 0.6
        )
        Rectangle()
            .colorEffect(style.shader(frame))
    }
}

/// Smooths raw analyzer values into something pleasant to look at.
final class SandFieldDriver {
    struct Frame {
        var time: Float
        var modes: SIMD4<Float>
        var blend: Float
        var levels: AudioLevels
        var tints: [SIMD3<Float>]
        var weights: SIMD4<Float>
        /// 0 with one sound, 1 from four sounds on: how busy the visual gets
        var richness: Float
    }

    /// One colour channel of the shader, owned by a sound while it is in the mix
    private struct Slot {
        var soundID: Sound.ID?
        var tint = SIMD3<Float>(1, 1, 1)
        var weight: Float = 0
    }

    private var lastDate: Date?
    private var time: Float = 0
    private var levels = AudioLevels(centroid: 0.35)
    /// The shader blends a fixed number of colours
    private var slots = Array(repeating: Slot(), count: 4)
    private var richness: Float?

    func advance(to date: Date, analyzer: AudioAnalyzer, mix: [(sound: Sound, level: Float?)]) -> Frame {
        let dt = Float(min(max(date.timeIntervalSince(lastDate ?? date), 0), 1.0 / 15))
        lastDate = date

        var (measured, stamp) = analyzer.snapshot()
        let isSilent = CACurrentMediaTime() - stamp > 0.3
        if isSilent { measured.loudness = 0; measured.transient = 0 }

        func approach(_ value: inout Float, _ target: Float, rate: Float) {
            value += (target - value) * (1 - exp(-rate * dt))
        }
        approach(&levels.loudness, measured.loudness, rate: 3)
        approach(&levels.transient, measured.transient, rate: measured.transient > levels.transient ? 18 : 4)
        // Spectral shape stays frozen while silent, so the sand settles where it was
        if !isSilent {
            approach(&levels.low, measured.low, rate: 2)
            approach(&levels.mid, measured.mid, rate: 2)
            approach(&levels.high, measured.high, rate: 2)
            approach(&levels.centroid, measured.centroid, rate: 0.8)
        }

        updateSlots(mix: mix, approach: approach)

        time += dt * (0.03 + 0.9 * levels.loudness)

        // More sounds, more going on: full richness from four sounds on
        let targetRichness = min(max(Float(mix.count - 1) / 3, 0), 1)
        var currentRichness = richness ?? targetRichness
        approach(&currentRichness, targetRichness, rate: 1.5)
        richness = currentRichness

        // Darker sounds give big, simple figures, brighter ones and bigger mixes busier ones
        let base = 1.5 + levels.centroid * 4.5 + currentRichness * 1.2
        let modes = SIMD4<Float>(
            base + 0.5 * sin(time * 0.11),
            base + 2.1 + 0.7 * sin(time * 0.07 + 1),
            base * 1.35 + 1 + 0.6 * sin(time * 0.09 + 2),
            base * 1.35 + 3.2 + 0.8 * sin(time * 0.05 + 3)
        )
        let blend = 0.5 + 0.5 * sin(time * 0.13) * (0.4 + levels.high)

        return Frame(time: time, modes: modes, blend: min(max(blend, 0), 1), levels: levels,
                     tints: slots.map(\.tint),
                     weights: SIMD4(slots.map(\.weight)),
                     richness: currentRichness)
    }

    private func updateSlots(mix allSounds: [(sound: Sound, level: Float?)], approach: (inout Float, Float, Float) -> Void) {
        let isFirstMix = slots.allSatisfy { $0.weight < 0.001 }

        // With more sounds than colours the loudest ones get them; current owners get a small
        // head start so colours don't flicker between sounds of similar loudness
        let owners = Set(slots.compactMap(\.soundID))
        func score(_ entry: (sound: Sound, level: Float?)) -> Float {
            (entry.level ?? 0.5) + (owners.contains(entry.sound.id) ? 0.1 : 0)
        }
        let mix = Array(allSounds.sorted { score($0) > score($1) }.prefix(slots.count))

        // Sounds that left the mix fade out and free their slot
        let activeIDs = Set(mix.map(\.sound.id))
        for i in slots.indices where slots[i].soundID.map({ !activeIDs.contains($0) }) ?? false {
            approach(&slots[i].weight, 0, 1.5)
            if slots[i].weight < 0.005 { slots[i].soundID = nil }
        }

        for (sound, level) in mix {
            let index = slots.firstIndex { $0.soundID == sound.id }
                ?? slots.firstIndex { $0.soundID == nil }
                ?? slots.indices.min { slots[$0].weight < slots[$1].weight }!
            if slots[index].soundID != sound.id {
                slots[index] = Slot(soundID: sound.id, tint: sound.tint.rgb, weight: 0)
            }
            // Quiet sounds still keep a share of the sand; no measurement keeps the colours as they are
            guard let level else { continue }
            let target = 0.3 + level
            if isFirstMix {
                slots[index].weight = target
            } else {
                approach(&slots[index].weight, target, 1.5)
            }
        }
    }
}

extension Color {
    var rgb: SIMD3<Float> {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD3(Float(r), Float(g), Float(b))
    }
}
