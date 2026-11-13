import SwiftUI

/// Turns the meter's fine spectrum into calm ray lengths for the ring and keeps the clock.
final class SpectrumRingDriver {
    struct Frame {
        var time: Float
        var spectrum: [Float]
        var loudness: Float
        var kick: Float
        var energy: Float
    }

    /// dB range shown under the loudest band of the moment
    private static let range: Float = 30
    /// Tilt so the naturally quieter highs still reach out (dB per octave)
    private static let tilt: Float = 3

    private var lastDate: Date?
    private var time: Float = 0
    private var spectrum = [Float](repeating: 0, count: SpectrumMeter.fineCount)
    /// Slowly following peak level, so the rays don't pump with every frame
    private var peakDB: Float = -40
    private var loudness: Float = 0.3
    private var kick: Float = 0

    func advance(to date: Date, meter: SpectrumMeter, isPaused: Bool) -> Frame {
        let dt = Float(min(max(date.timeIntervalSince(lastDate ?? date), 0), 1.0 / 15))
        lastDate = date
        let measured = isPaused ? nil : meter.snapshot()

        func approach(_ value: inout Float, _ target: Float, rate: Float) {
            value += (target - value) * (1 - exp(-rate * dt))
        }

        let count = spectrum.count
        var target = [Float](repeating: 0, count: count)
        if let measured, measured.fineDB.count == count {
            let octaves = log2(Float(12000) / 60)
            var tilted = measured.fineDB
            for i in 0..<count { tilted[i] += Self.tilt * octaves * Float(i) / Float(count - 1) }
            approach(&peakDB, tilted.max() ?? peakDB, rate: 1.5)
            // Quiet mixes draw shorter rays overall
            let gain = 0.75 + 0.25 * measured.loudness
            for i in 0..<count {
                let level = min(max((tilted[i] - (peakDB - Self.range)) / Self.range, 0), 1)
                target[i] = pow(level, 0.7) * gain
            }
        } else {
            // Without sound: short rays breathing slowly round the ring
            for i in 0..<count {
                let a = Float(i) / Float(count) * 2 * .pi
                target[i] = 0.06 + 0.04 * sin(a * 3 + time * 0.4) * sin(a * 2 - time * 0.27)
            }
        }
        for i in 0..<count {
            var v = spectrum[i]
            approach(&v, target[i], rate: target[i] > v ? 14 : 4)
            spectrum[i] = v
        }

        approach(&loudness, measured?.loudness ?? 0.15, rate: 2.5)
        let transient = measured?.transient ?? 0
        approach(&kick, transient, rate: transient > kick ? 15 : 3)
        time += dt
        let energy = spectrum.reduce(0, +) / Float(count)
        return Frame(time: time, spectrum: spectrum, loudness: loudness, kick: kick, energy: energy)
    }
}

/// Full-screen spectrum sun in the upper half of the main screen: rays from a sphere over a drifting nebula.
struct SpectrumRingBackground: View {
    let meter: SpectrumMeter
    let isPaused: Bool
    /// Ring centre as a fraction of the view height
    var centerY: Float = 0.37
    @State private var driver = SpectrumRingDriver()

    var body: some View {
        TimelineView(.animation) { context in
            let f = driver.advance(to: context.date, meter: meter, isPaused: isPaused)
            Rectangle()
                .colorEffect(ShaderLibrary.spectrumRing(
                    .boundingRect,
                    .float(f.time),
                    .float(centerY),
                    .float4(f.loudness, f.kick, f.energy, 0),
                    .floatArray(f.spectrum)
                ))
        }
        .background(.black)
    }
}
