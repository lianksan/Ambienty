import Foundation
import Accelerate
import AVFoundation
import QuartzCore

/// What the visual knows about the sound right now. All values are 0...1.
struct AudioLevels {
    var loudness: Float = 0   // overall RMS, mapped from dBFS
    var low: Float = 0        // share of spectral power below 250 Hz
    var mid: Float = 0        // 250 Hz ... 2 kHz
    var high: Float = 0       // above 2 kHz
    var centroid: Float = 0   // log-frequency centre of mass: 0 dark ... 1 bright
    var transient: Float = 0  // short peaks above the running level (rain drops, crackles)
}

/// Loudness of a single sound in the mix, fed from a tap on its player node.
final class LevelMeter {
    private let lock = NSLock()
    private var level: Float = 0
    private var stamp: CFTimeInterval = 0

    func process(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return }
        var meanSquare: Float = 0
        vDSP_measqv(channels[0], 1, &meanSquare, vDSP_Length(buffer.frameLength))
        let db = 10 * log10(meanSquare + 1e-12)
        lock.lock()
        level = min(max((db + 55) / 45, 0), 1)
        stamp = CACurrentMediaTime()
        lock.unlock()
    }

    /// Latest level, or nil when nothing has been measured recently (paused or still loading).
    func currentLevel() -> Float? {
        lock.lock()
        defer { lock.unlock() }
        return CACurrentMediaTime() - stamp > 0.3 ? nil : level
    }
}

/// Consumes buffers from an engine tap on the audio thread and keeps the latest levels.
final class AudioAnalyzer {
    private let fftSize = 1024
    private let blockSize = 256
    private let fft: vDSP.FFT<DSPSplitComplex>
    private let window: [Float]
    private let mono: UnsafeMutablePointer<Float>
    private let outReal: UnsafeMutablePointer<Float>
    private let outImag: UnsafeMutablePointer<Float>
    private let inReal: UnsafeMutablePointer<Float>
    private let inImag: UnsafeMutablePointer<Float>
    private let power: UnsafeMutablePointer<Float>
    private let accum: UnsafeMutablePointer<Float>
    private var runningDB: Float = -60

    /// Points in the waveform the visual draws
    static let wavePoints = 128
    /// Recent samples of the mix in mono, newest at `ringIndex - 1`; audio thread only
    private let ringSize = 8192
    private let ring: UnsafeMutablePointer<Float>
    private var ringIndex = 0
    /// Samples the waveform spans, following the pitch so it always shows a few periods
    private var waveSpan: Float = 1024
    private let wave: UnsafeMutablePointer<Float>

    private let lock = NSLock()
    private var latest = AudioLevels()
    private var latestTime: CFTimeInterval = 0
    private var latestWave = [Float](repeating: 0, count: AudioAnalyzer.wavePoints)

    init() {
        fft = vDSP.FFT(log2n: vDSP_Length(log2(Double(fftSize))), radix: .radix2, ofType: DSPSplitComplex.self)!
        window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: fftSize, isHalfWindow: false)
        mono = .allocate(capacity: fftSize)
        let half = fftSize / 2
        outReal = .allocate(capacity: half)
        outImag = .allocate(capacity: half)
        inReal = .allocate(capacity: half)
        inImag = .allocate(capacity: half)
        power = .allocate(capacity: half)
        accum = .allocate(capacity: half)
        ring = .allocate(capacity: ringSize)
        ring.initialize(repeating: 0, count: ringSize)
        wave = .allocate(capacity: Self.wavePoints)
    }

    deinit {
        [mono, outReal, outImag, inReal, inImag, power, accum, ring, wave].forEach { $0.deallocate() }
    }

    /// Latest levels and the time they were measured (CACurrentMediaTime).
    func snapshot() -> (AudioLevels, CFTimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        return (latest, latestTime)
    }

    /// Latest stretch of the actual sound wave, -1...1, starting on a rising zero crossing
    /// so a steady tone stands still instead of sliding.
    func waveform() -> [Float] {
        lock.lock()
        defer { lock.unlock() }
        return latestWave
    }

    func process(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData else { return }
        let frames = Int(buffer.frameLength)
        let channelCount = Int(buffer.format.channelCount)
        guard frames >= fftSize, channelCount > 0 else { return }
        let sampleRate = Float(buffer.format.sampleRate)
        let half = fftSize / 2

        // Loudness and transients from short blocks of the first channel
        var sumSquares: Float = 0
        var loudestBlock: Float = -120
        var blocks = 0
        for start in stride(from: 0, through: frames - blockSize, by: blockSize) {
            var meanSquare: Float = 0
            vDSP_measqv(channels[0] + start, 1, &meanSquare, vDSP_Length(blockSize))
            sumSquares += meanSquare
            loudestBlock = max(loudestBlock, 10 * log10(meanSquare + 1e-12))
            blocks += 1
        }
        let db = 10 * log10(sumSquares / Float(blocks) + 1e-12)
        runningDB += (db - runningDB) * 0.05

        // Spectrum averaged over consecutive windows, mixed to mono
        vDSP_vclr(accum, 1, vDSP_Length(half))
        var hops = 0
        for start in stride(from: 0, through: frames - fftSize, by: fftSize) {
            mono.update(from: channels[0] + start, count: fftSize)
            if channelCount > 1 {
                for c in 1..<channelCount {
                    vDSP_vadd(mono, 1, channels[c] + start, 1, mono, 1, vDSP_Length(fftSize))
                }
            }
            vDSP_vmul(mono, 1, window, 1, mono, 1, vDSP_Length(fftSize))

            var input = DSPSplitComplex(realp: inReal, imagp: inImag)
            var output = DSPSplitComplex(realp: outReal, imagp: outImag)
            mono.withMemoryRebound(to: DSPComplex.self, capacity: half) {
                vDSP_ctoz($0, 2, &input, 1, vDSP_Length(half))
            }
            fft.forward(input: input, output: &output)
            vDSP_zvmags(&output, 1, power, 1, vDSP_Length(half))
            vDSP_vadd(accum, 1, power, 1, accum, 1, vDSP_Length(half))
            hops += 1
        }

        let binWidth = sampleRate / Float(fftSize)
        let minLog = log2(Float(40)), maxLog = log2(Float(12000))
        var low: Float = 0, mid: Float = 0, high: Float = 0
        var weighted: Float = 0
        for bin in 1..<half {
            let frequency = Float(bin) * binWidth
            let p = accum[bin]
            if frequency < 250 { low += p } else if frequency < 2000 { mid += p } else { high += p }
            weighted += p * min(max(log2(frequency), minLog), maxLog)
        }
        let total = low + mid + high

        // Strongest frequency above 30 Hz sets how much time the waveform spans: four periods
        var peakBin = 1
        for bin in max(Int(30 / binWidth), 1)..<half where accum[bin] > accum[peakBin] { peakBin = bin }
        let period = sampleRate / (Float(peakBin) * binWidth)
        captureWave(channels: channels, channelCount: channelCount, frames: frames, period: period)

        var levels = AudioLevels()
        levels.loudness = clamp((db + 55) / 45)
        levels.transient = clamp((loudestBlock - runningDB - 2) / 8)
        if total > 1e-9 {
            levels.low = low / total
            levels.mid = mid / total
            levels.high = high / total
            levels.centroid = clamp((weighted / total - minLog) / (maxLog - minLog))
        }

        lock.lock()
        latest = levels
        latestTime = CACurrentMediaTime()
        lock.unlock()
    }

    private func captureWave(channels: UnsafePointer<UnsafeMutablePointer<Float>>, channelCount: Int, frames: Int, period: Float) {
        let gain = 1 / Float(channelCount)
        for frame in 0..<frames {
            var sample: Float = 0
            for c in 0..<channelCount { sample += channels[c][frame] }
            ring[ringIndex] = sample * gain
            ringIndex = (ringIndex + 1) % ringSize
        }
        func at(_ i: Int) -> Float { ring[((i % ringSize) + ringSize) % ringSize] }

        // Eased, so noisy sounds whose strongest frequency jumps around don't make the wave twitch
        waveSpan += (min(max(period * 4, 256), 4096) - waveSpan) * 0.25
        let span = Int(waveSpan)

        // Latest rising zero crossing that still leaves a full span after it
        var start = ringIndex - span
        let searchEnd = start - Int(min(period, 4096))
        var i = start
        while i > searchEnd {
            if at(i - 1) < 0, at(i) >= 0 { start = i; break }
            i -= 1
        }

        // Each point averages its share of samples, which smooths noise like the ear would
        let step = Float(span) / Float(Self.wavePoints)
        var peak: Float = 0
        for point in 0..<Self.wavePoints {
            let from = start + Int(Float(point) * step)
            let count = max(Int(Float(point + 1) * step) - Int(Float(point) * step), 1)
            var sum: Float = 0
            for j in 0..<count { sum += at(from + j) }
            wave[point] = sum / Float(count)
            peak = max(peak, abs(wave[point]))
        }
        let scale = 1 / max(peak, 0.02)

        lock.lock()
        for point in 0..<Self.wavePoints { latestWave[point] = wave[point] * scale }
        lock.unlock()
    }

    private func clamp(_ value: Float) -> Float { min(max(value, 0), 1) }
}
