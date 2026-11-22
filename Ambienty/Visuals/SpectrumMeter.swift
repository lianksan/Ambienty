import AVFoundation
import Accelerate
import QuartzCore

/// What the background knows about the sound right now; all values are 0...1.
struct SoundLevels {
    var low: Float = 0.4
    var mid: Float = 0.4
    var high: Float = 0.4
    var loudness: Float = 0
    /// Log-frequency centre of mass: 0 dark (river, train) ... 1 bright (rain, fire)
    var brightness: Float = 0.5
    /// Short peaks above the running level (drops, crackles)
    var transient: Float = 0
    /// 8 log-spaced bands, ~90 Hz ... ~11 kHz
    var bands = SIMD8<Float>(repeating: 0.4)
    /// `SpectrumMeter.fineCount` log-spaced bands, ~60 Hz ... ~12 kHz, raw power in dB
    var fineDB: [Float] = []
}

/// Measures the whole mix from an engine tap on the audio thread; read from the main thread.
final class SpectrumMeter {
    private static let size = 1024
    static let fineCount = 64
    private static let fineLow: Float = 60
    private static let fineHigh: Float = 12000
    private let dft = vDSP.DFT(count: size, direction: .forward, transformType: .complexComplex, ofType: Float.self)
    private let window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized,
                                     count: size, isHalfWindow: false)
    private let zeros = [Float](repeating: 0, count: size)
    private var mono = [Float](repeating: 0, count: size)
    private var runningDB: Float = -60

    private let lock = NSLock()
    private var latest = SoundLevels()
    private var stamp: CFTimeInterval = 0

    func process(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData, let dft else { return }
        let frames = Int(buffer.frameLength)
        let channels = Int(buffer.format.channelCount)
        guard frames > 0, channels > 0 else { return }
        let n = Self.size

        // Newest samples in mono, zero padded at the front when the buffer is short
        let count = min(frames, n)
        let start = frames - count
        for i in 0..<n { mono[i] = 0 }
        let scale = 1 / Float(channels)
        for c in 0..<channels {
            let samples = data[c] + start
            for i in 0..<count { mono[n - count + i] += samples[i] * scale }
        }

        var levels = SoundLevels()

        let rms = vDSP.rootMeanSquare(mono)
        let db = 20 * log10(rms + 1e-9)
        levels.loudness = min(max((db + 50) / 40, 0), 1)

        // Transient: the loudest quarter of the buffer against the running level
        var peakDB: Float = -120
        for q in 0..<4 {
            let block = mono[(q * n / 4)..<((q + 1) * n / 4)]
            peakDB = max(peakDB, 20 * log10(vDSP.rootMeanSquare(block) + 1e-9))
        }
        levels.transient = min(max((peakDB - runningDB - 4) / 10, 0), 1)
        runningDB += (db - runningDB) * 0.05

        // Spectrum
        let windowed = vDSP.multiply(mono, window)
        let out = dft.transform(inputReal: windowed, inputImaginary: zeros)
        let rate = Float(buffer.format.sampleRate)
        var low: Float = 0, mid: Float = 0, high: Float = 0
        var lowN: Float = 0, midN: Float = 0, highN: Float = 0
        var moment: Float = 0, total: Float = 0
        var bandPower = SIMD8<Float>(repeating: 0), bandBins = SIMD8<Float>(repeating: 0)
        for i in 1..<(n / 2) {
            let f = Float(i) * rate / Float(n)
            let p = out.real[i] * out.real[i] + out.imaginary[i] * out.imaginary[i]
            if f < 250 { low += p; lowN += 1 }
            else if f < 2000 { mid += p; midN += 1 }
            else if f < 12000 { high += p; highN += 1 }
            if f >= 90, f < 11000 {
                let b = min(Int(log(f / 90) / log(11000 / 90) * 8), 7)
                bandPower[b] += p
                bandBins[b] += 1
            }
            if f > 100, f < 8000 {
                moment += p * log2(f / 100)
                total += p
            }
        }
        func level(_ power: Float, _ bins: Float) -> Float {
            let db = 10 * log10(power / max(bins, 1) + 1e-12)
            return min(max((db + 40) / 50, 0), 1)
        }
        levels.low = level(low, lowN)
        levels.mid = level(mid, midN)
        levels.high = level(high, highN)
        for b in 0..<8 { levels.bands[b] = level(bandPower[b], bandBins[b]) }
        // Fine log-spaced bands; the lowest ones are narrower than one FFT bin and take the nearest bin
        let binHz = rate / Float(n)
        var fine = [Float](repeating: -120, count: Self.fineCount)
        for b in 0..<Self.fineCount {
            let f0 = Self.fineLow * pow(Self.fineHigh / Self.fineLow, Float(b) / Float(Self.fineCount))
            let f1 = Self.fineLow * pow(Self.fineHigh / Self.fineLow, Float(b + 1) / Float(Self.fineCount))
            var lo = Int((f0 / binHz).rounded(.up)), hi = Int((f1 / binHz).rounded(.down))
            if hi < lo { lo = max(1, Int(((f0 + f1) * 0.5 / binHz).rounded())); hi = lo }
            hi = min(hi, n / 2 - 1)
            guard lo <= hi else { continue }
            var power: Float = 0
            for i in lo...hi { power += out.real[i] * out.real[i] + out.imaginary[i] * out.imaginary[i] }
            fine[b] = 10 * log10(power / Float(hi - lo + 1) + 1e-12)
        }
        levels.fineDB = fine
        levels.brightness = total > 0 ? min(max(moment / total / log2(80), 0), 1) : 0.5

        lock.lock()
        latest = levels
        stamp = CACurrentMediaTime()
        lock.unlock()
    }

    /// Latest levels, or nil when nothing has been measured recently (paused or silent).
    func snapshot() -> SoundLevels? {
        lock.lock()
        defer { lock.unlock() }
        return CACurrentMediaTime() - stamp > 0.3 ? nil : latest
    }
}
