import SwiftUI

/// Turns the meter into band amplitudes for the volumetric wave and keeps its clock.
/// A band bends the sheet only while its level is changing: a steady sound, however loud,
/// leaves the sheet flat, and so does a change of volume alone; a change of timbre swells
/// it and then settles back.
final class VolumeWaveDriver {
    struct Frame {
        var time: Float
        var amps: SIMD8<Float>
        var loudness: Float
        var brightness: Float
        var kick: Float
    }

    private var lastDate: Date?
    private var time: Float = 0
    private var amps = SIMD8<Float>(repeating: 0)
    /// Band levels smoothed over ~0.15 s and ~1.5 s; their gap is how fast the band is changing
    private var fast: SIMD8<Float>?
    private var slow = SIMD8<Float>(repeating: 0)
    private var loudness: Float = 0.3
    private var brightness: Float = 0.5
    private var kick: Float = 0

    func advance(to date: Date, meter: SpectrumMeter, isPaused: Bool) -> Frame {
        let dt = Float(min(max(date.timeIntervalSince(lastDate ?? date), 0), 1.0 / 15))
        lastDate = date
        let measured = isPaused ? nil : meter.snapshot()

        func approach(_ value: inout Float, _ target: Float, rate: Float) {
            value += (target - value) * (1 - exp(-rate * dt))
        }
        func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
            let t = min(max((x - a) / (b - a), 0), 1)
            return t * t * (3 - 2 * t)
        }

        // The shape of the spectrum without its overall level, so a volume change alone stays flat
        let shape = measured.map { $0.bands - $0.bands.sum() / 8 }
        if let shape {
            if fast == nil { fast = shape; slow = shape }
        } else {
            fast = nil
        }
        for i in 0..<8 {
            var target: Float = 0
            if let shape, var f = fast?[i] {
                var sl = slow[i]
                approach(&f, shape[i], rate: 7)
                approach(&sl, f, rate: 0.7)
                fast?[i] = f
                slow[i] = sl
                // Low bands span few FFT bins and jitter more on steady noise: wider dead zone
                let deadZone = 0.035 + 0.035 * (1 - Float(i) / 7)
                target = smoothstep(deadZone, deadZone + 0.12, abs(f - sl))
            }
            var a = amps[i]
            approach(&a, target, rate: target > a ? 4 : 0.8)
            amps[i] = a
        }
        approach(&loudness, measured?.loudness ?? 0.3, rate: 2.5)
        if let measured { approach(&brightness, min(max((measured.brightness - 0.2) / 0.5, 0), 1), rate: 0.6) }
        let transient = measured?.transient ?? 0
        approach(&kick, transient, rate: transient > kick ? 15 : 3)

        time += dt * (measured == nil ? 0.4 : 1)
        return Frame(time: time, amps: amps, loudness: loudness, brightness: brightness, kick: kick)
    }
}

/// Full-screen volumetric sound wave behind the main screen, built from the mix's spectrum.
struct VolumeWaveBackground: View {
    let meter: SpectrumMeter
    let isPaused: Bool
    @State private var driver = VolumeWaveDriver()

    var body: some View {
        TimelineView(.animation) { context in
            let f = driver.advance(to: context.date, meter: meter, isPaused: isPaused)
            Rectangle()
                .colorEffect(ShaderLibrary.volumeWave(
                    .boundingRect,
                    .float(f.time),
                    .float4(f.amps[0], f.amps[1], f.amps[2], f.amps[3]),
                    .float4(f.amps[4], f.amps[5], f.amps[6], f.amps[7]),
                    .float4(f.loudness, f.brightness, f.kick, 0)
                ))
        }
        .background(.black)
    }
}
