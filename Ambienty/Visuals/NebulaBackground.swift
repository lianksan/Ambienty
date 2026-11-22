import SwiftUI

/// Numbers behind a `ThreadCharacter`. The shape of a sound's line is its real loudness over
/// the last second; the character only sets how strongly that shows and how the line idles.
/// Shifts are sideways, in units of the half-width of the line's glow.
struct ThreadProfile {
    /// Slow sway of the whole line: size and speed in radians per second
    var swell: Float, swellSpeed: Float
    /// Brightness pulsing: depth and speed
    var breath: Float, breathRate: Float
    /// How far 10 dB of loudness pushes the line sideways
    var gain: Float

    init(_ character: ThreadCharacter) {
        switch character {
        case .steady:  self.init(swell: 0.10, swellSpeed: 0.35, breath: 0.12, breathRate: 0.6, gain: 0.6)
        case .pulse:   self.init(swell: 0.08, swellSpeed: 0.30, breath: 0.20, breathRate: 1.2, gain: 0.8)
        case .grain:   self.init(swell: 0.05, swellSpeed: 0.40, breath: 0.08, breathRate: 0.9, gain: 0.8)
        case .swell:   self.init(swell: 0.50, swellSpeed: 0.50, breath: 0.20, breathRate: 0.4, gain: 0.8)
        case .flutter: self.init(swell: 0.15, swellSpeed: 0.90, breath: 0.15, breathRate: 1.5, gain: 1.0)
        case .rhythm:  self.init(swell: 0.05, swellSpeed: 0.30, breath: 0.10, breathRate: 1.3, gain: 1.0)
        case .flicker: self.init(swell: 0.08, swellSpeed: 0.40, breath: 0.10, breathRate: 1.7, gain: 1.0)
        }
    }

    private init(swell: Float, swellSpeed: Float, breath: Float, breathRate: Float, gain: Float) {
        self.swell = swell; self.swellSpeed = swellSpeed
        self.breath = breath; self.breathRate = breathRate
        self.gain = gain
    }

    /// The same character, shifted a little so two sounds that share it don't move in step.
    /// - amount: 0...1, fixed per sound
    func varied(by amount: Float) -> ThreadProfile {
        var p = self
        let k = 0.85 + 0.3 * amount
        p.swellSpeed *= k
        p.breathRate *= 2 - k
        return p
    }

    /// In the order of the shader's neb::Voice, between alpha, level and seed at the front and tint at the end
    var packed: [Float] { [swell, swellSpeed, breath, breathRate, gain] }
}

/// Keeps the nebula's clock and glow, and a voice (a pair of flying lines) per sound in the mix.
final class NebulaDriver {
    struct Frame {
        var time: Float
        var glow: Float
        /// `floatsPerVoice` values per voice, in the order of the shader's neb::Voice
        var voices: [Float]
        /// `historyLength` slices of loudness per voice, newest first
        var history: [Float]
    }

    /// Sounds past this many get no lines (neb::MAX_VOICES)
    static let maxVoices = 6
    static let floatsPerVoice = 11
    /// Slices of loudness drawn along a line, about 1.1 seconds (neb::HISTORY)
    static let historyLength = 96
    /// Shown while the mix is empty, so the sky isn't bare: pale smooth lines
    private static let idleID = "nebula.idle"
    private static let idleTint = SIMD3<Float>(0.62, 0.72, 0.95)

    private struct Voice {
        let id: Sound.ID
        let profile: ThreadProfile
        let tint: SIMD3<Float>
        let seed: Float
        /// Visibility: fades in when the sound joins the mix, out when it leaves
        var alpha: Float = 0
        /// How much of the loudness shows in the line; 0 leaves a smooth curve
        var level: Float = 0
        /// 0...1: a sound whose loudness comes and goes (waves) shows its lines only while it's up
        var presence: Float = 1
        /// Last loudness heard; kept through a pause so the line flattens instead of snapping
        var history = [Float](repeating: 0, count: NebulaDriver.historyLength)
    }

    private var lastDate: Date?
    private var time: Float = 0
    /// 0 paused ... 1 playing, eased in and out: the flight, the glow and how much the lines
    /// bend all follow it, so starting and pausing glide instead of jolting
    private var awake: Float = 0
    /// First stage of `awake`'s easing: following through two stages gives it a soft start
    /// as well as a soft finish
    private var awakeLead: Float = 0
    private var glow: Float = 0.75
    private var voices: [Voice] = []

    func advance(to date: Date, meter: SpectrumMeter, isPaused: Bool,
                 sounds: [Sound], volumes: [Sound.ID: Float],
                 envelopes: [Sound.ID: EnvelopeMeter]) -> Frame {
        let dt = Float(min(max(date.timeIntervalSince(lastDate ?? date), 0), 1.0 / 15))
        lastDate = date
        func approach(_ value: inout Float, _ target: Float, rate: Float) {
            value += (target - value) * (1 - exp(-rate * dt))
        }

        // Settles in about two and a half seconds either way
        approach(&awakeLead, isPaused ? 0 : 1, rate: 1.8)
        approach(&awake, awakeLead, rate: 1.8)
        // On pause the flight eases down to a full stop. With no sounds at all (which is
        // also "paused" for the player) it keeps drifting slowly, so the screen isn't frozen
        let restingSpeed: Float = sounds.isEmpty ? 0.3 : 0
        let speed = restingSpeed + (1 - restingSpeed) * awake
        let loudness = min(max(meter.snapshot()?.loudness ?? 0.3, 0), 1)
        approach(&glow, 0.85 + 0.35 * loudness, rate: 0.8)
        time += dt * speed

        var wanted: [Sound.ID: Sound?] = [:]
        if sounds.isEmpty {
            wanted[Self.idleID] = .some(nil)
        } else {
            for sound in sounds.prefix(Self.maxVoices) { wanted[sound.id] = sound }
        }
        for (id, sound) in wanted where !voices.contains(where: { $0.id == id }) {
            let seed = Self.seed(for: id)
            voices.append(Voice(id: id,
                                profile: ThreadProfile(sound?.character ?? .steady).varied(by: seed),
                                tint: sound?.tint ?? Self.idleTint, seed: seed))
        }
        for i in voices.indices {
            let id = voices[i].id
            guard let entry = wanted[id] else {
                approach(&voices[i].alpha, 0, rate: 1.2)
                continue
            }
            // A sound turned all the way down has no lines; they come back as the volume rises.
            // Faster than the fade on joining the mix, so the lines follow the slider
            let audible: Float = entry == nil ? 1 : min(max(volumes[id] ?? 1, 0), 1).squareRoot()
            approach(&voices[i].alpha, audible, rate: audible < voices[i].alpha ? 5 : 2.5)
            // Paused, the envelope stops and the last loudness heard stays on the line; `awake`
            // smooths it away as the flight slows
            guard entry != nil, let envelope = envelopes[id] else {
                // The idle voice: a smooth curve
                approach(&voices[i].level, 0, rate: 1.5)
                approach(&voices[i].presence, 1, rate: 2)
                continue
            }
            guard !isPaused else { continue }
            if let history = envelope.history(count: Self.historyLength) {
                voices[i].history = Self.rounded(history)
            }
            let heard = envelope.snapshot()
            // The line bends in full while the sound is at its loudest and straightens as it
            // dies away: between two sea waves it lies flat. A sound that stays level keeps
            // its presence at 1 and always bends in full
            approach(&voices[i].level, heard?.presence ?? 0, rate: 3)
            approach(&voices[i].presence, heard?.presence ?? 1, rate: 4)
        }
        voices.removeAll { wanted[$0.id] == nil && $0.alpha < 0.004 }

        var packed: [Float] = []
        var history: [Float] = []
        for voice in voices.prefix(Self.maxVoices) {
            packed += [voice.alpha * voice.presence, voice.level * awake, voice.seed * 40] + voice.profile.packed
                    + [voice.tint.x, voice.tint.y, voice.tint.z]
            history += voice.history
        }
        // The shader always gets at least one (invisible) voice: an empty array has no pointer
        if packed.isEmpty {
            packed = [Float](repeating: 0, count: Self.floatsPerVoice)
            history = [Float](repeating: 0, count: Self.historyLength)
        }
        // A little dimmer while paused
        return Frame(time: time, glow: glow * (0.85 + 0.15 * awake), voices: packed, history: history)
    }

    /// Rounds off the corners of a loudness trace so a knock draws as a soft hump, not a spike.
    /// Five passes of a 1-2-1 blur spread each slice over about 40 ms: a single knock keeps
    /// its place and most of its height, beats faster than about 15 a second start to merge
    private static func rounded(_ values: [Float]) -> [Float] {
        var a = values, b = values
        let last = values.count - 1
        guard last > 1 else { return values }
        for _ in 0..<5 {
            b[0] = (3 * a[0] + a[1]) / 4
            b[last] = (3 * a[last] + a[last - 1]) / 4
            for i in 1..<last { b[i] = (a[i - 1] + 2 * a[i] + a[i + 1]) / 4 }
            swap(&a, &b)
        }
        return a
    }

    /// 0...1, the same for a sound on every launch (String.hashValue isn't)
    private static func seed(for id: Sound.ID) -> Float {
        let hash = id.utf8.reduce(UInt32(5381)) { ($0 &* 33) ^ UInt32($1) }
        return Float(hash % 1000) / 1000
    }
}

/// Full-screen slow flight through a nebula behind the main screen.
/// Every sound in the mix flies through it as a pair of lines in its own colour,
/// bent by its loudness over the last second.
struct NebulaBackground: View {
    let meter: SpectrumMeter
    let isPaused: Bool
    let sounds: [Sound]
    let volumes: [Sound.ID: Float]
    let envelopes: [Sound.ID: EnvelopeMeter]
    /// Capsules, in global space, where the nebula shows through frosted glass
    var glassFrames: [CGRect] = []
    /// Where the middle of the picture is, in this view's coordinates; nil is the view's own middle.
    /// Only the picture moves, the view keeps its size
    var centerX: CGFloat?
    @State private var driver = NebulaDriver()

    private static let glassBlurRadius: CGFloat = 20

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation) { context in
                let f = driver.advance(to: context.date, meter: meter, isPaused: isPaused,
                                       sounds: sounds, volumes: volumes, envelopes: envelopes)
                // In this view's own coordinates: on iPad it starts to the right of the sidebar
                let origin = proxy.frame(in: .global).origin
                let capsules = glassFrames.map { $0.offsetBy(dx: -origin.x, dy: -origin.y) }
                // The same picture for any piece of the screen: `area` is that piece in this view's coordinates
                let shift = (centerX ?? proxy.size.width / 2) - proxy.size.width / 2
                let shader = { (area: CGRect) in
                    ShaderLibrary.nebula(.float4(Float(shift - area.minX), Float(-area.minY),
                                                 Float(proxy.size.width), Float(proxy.size.height)),
                                         .float(f.time), .float(f.glow),
                                         .floatArray(f.voices), .floatArray(f.history))
                }
                ZStack(alignment: .topLeading) {
                    Rectangle()
                        .colorEffect(shader(CGRect(origin: .zero, size: proxy.size)))
                    // The same frame through a real Gaussian blur, cut out where the glass is.
                    // Only the strip the pills sit in is drawn again, not the whole screen
                    if let strip = Self.strip(around: capsules) {
                        Rectangle()
                            .frame(width: strip.width, height: strip.height)
                            .colorEffect(shader(strip))
                            .blur(radius: Self.glassBlurRadius, opaque: true)
                            .saturation(1.3)
                            .mask {
                                ZStack(alignment: .topLeading) {
                                    ForEach(Array(capsules.enumerated()), id: \.offset) { _, rect in
                                        Capsule()
                                            .frame(width: rect.width, height: rect.height)
                                            .offset(x: rect.minX - strip.minX, y: rect.minY - strip.minY)
                                    }
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            }
                            .offset(x: strip.minX, y: strip.minY)
                    }
                }
            }
        }
        .background(.black)
    }

    /// The area around all the pills, with room for the blur to reach past their edges
    private static func strip(around capsules: [CGRect]) -> CGRect? {
        guard let first = capsules.first else { return nil }
        return capsules.dropFirst().reduce(first) { $0.union($1) }
            .insetBy(dx: -2 * Self.glassBlurRadius, dy: -2 * Self.glassBlurRadius)
    }
}

/// The nebula with its centre as an animatable value, so the picture glides to a new centre while
/// the view itself keeps its size.
struct CenteredNebula: View, Animatable {
    let meter: SpectrumMeter
    let isPaused: Bool
    let sounds: [Sound]
    let volumes: [Sound.ID: Float]
    let envelopes: [Sound.ID: EnvelopeMeter]
    let glassFrames: [CGRect]
    var centerX: CGFloat

    var animatableData: CGFloat {
        get { centerX }
        set { centerX = newValue }
    }

    var body: some View {
        NebulaBackground(meter: meter, isPaused: isPaused, sounds: sounds, volumes: volumes,
                         envelopes: envelopes, glassFrames: glassFrames, centerX: centerX)
    }
}
