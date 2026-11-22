import AVFoundation

/// Sounds synthesised on the fly instead of loaded from files.
enum Signal: Equatable {
    /// Pure sine tone at a frequency in Hz
    case tone(Double)
    /// Carrier in the left ear, carrier + beat in the right; the brain hears the difference
    case binaural(carrier: Double, beat: Double)
    case noise(NoiseColor)
}

enum NoiseColor: Equatable {
    case white, brown, gray
}

/// Renders a `Signal` into a stereo source node, sample by sample on the audio thread.
final class SignalGenerator {
    let format: AVAudioFormat
    private let signal: Signal
    private let sampleRate: Double

    // Oscillator phases, 0...1, per channel
    private var phase: (Double, Double) = (0, 0)
    // Noise filter state per channel: brown integrator and pink filter poles
    private var brown: (Float, Float) = (0, 0)
    private var pink: [Float] = Array(repeating: 0, count: 14)
    private var rng: UInt64 = 0x9E37_79B9_7F4A_7C15
    /// Fades in from silence so starting a sound never clicks
    private var gain: Float = 0

    private static let level: Float = 0.25

    init(signal: Signal, sampleRate: Double = 48_000) {
        self.signal = signal
        self.sampleRate = sampleRate
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
    }

    func makeNode() -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { [self] _, _, frameCount, bufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            guard buffers.count >= 2,
                  let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
                  let right = buffers[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            render(left: left, right: right, frames: Int(frameCount))
            return noErr
        }
    }

    private func render(left: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>, frames: Int) {
        let fadeStep: Float = 1 / Float(sampleRate * 0.05)
        for i in 0..<frames {
            gain = min(gain + fadeStep, 1)
            let (l, r) = nextSample()
            left[i] = l * gain * Self.level
            right[i] = r * gain * Self.level
        }
    }

    private func nextSample() -> (Float, Float) {
        switch signal {
        case .tone(let frequency):
            let value = Float(sin(2 * .pi * phase.0))
            phase.0 = (phase.0 + frequency / sampleRate).truncatingRemainder(dividingBy: 1)
            return (value, value)
        case .binaural(let carrier, let beat):
            let l = Float(sin(2 * .pi * phase.0)), r = Float(sin(2 * .pi * phase.1))
            phase.0 = (phase.0 + carrier / sampleRate).truncatingRemainder(dividingBy: 1)
            phase.1 = (phase.1 + (carrier + beat) / sampleRate).truncatingRemainder(dividingBy: 1)
            return (l, r)
        case .noise(let color):
            // Independent channels give the noise some width
            return (noise(color, channel: 0), noise(color, channel: 1))
        }
    }

    private func noise(_ color: NoiseColor, channel: Int) -> Float {
        let white = random()
        switch color {
        case .white:
            return white
        case .brown:
            return brownStep(white, channel: channel) * 3.5
        case .gray:
            // Rough inverse of the ear's loudness curve: pink body, lifted lows, a touch of highs
            let low = brownStep(white, channel: channel) * 3.5
            return 0.45 * pinkStep(white, channel: channel) + 0.45 * low + 0.15 * white
        }
    }

    /// Integrated white noise: energy falls 6 dB per octave
    private func brownStep(_ white: Float, channel: Int) -> Float {
        if channel == 0 {
            brown.0 = (brown.0 + 0.02 * white) / 1.02
            return brown.0
        }
        brown.1 = (brown.1 + 0.02 * white) / 1.02
        return brown.1
    }

    /// Paul Kellet's filter: energy falls 3 dB per octave
    private func pinkStep(_ white: Float, channel: Int) -> Float {
        let o = channel * 7
        pink[o] = 0.99886 * pink[o] + white * 0.0555179
        pink[o + 1] = 0.99332 * pink[o + 1] + white * 0.0750759
        pink[o + 2] = 0.96900 * pink[o + 2] + white * 0.1538520
        pink[o + 3] = 0.86650 * pink[o + 3] + white * 0.3104856
        pink[o + 4] = 0.55000 * pink[o + 4] + white * 0.5329522
        pink[o + 5] = -0.7616 * pink[o + 5] - white * 0.0168980
        let out = pink[o] + pink[o + 1] + pink[o + 2] + pink[o + 3] + pink[o + 4] + pink[o + 5] + pink[o + 6] + white * 0.5362
        pink[o + 6] = white * 0.115926
        return out * 0.11
    }

    /// xorshift, -1...1; allocation-free for the audio thread
    private func random() -> Float {
        rng ^= rng << 13
        rng ^= rng >> 7
        rng ^= rng << 17
        return Float(rng >> 40) / Float(1 << 23) - 1
    }
}
