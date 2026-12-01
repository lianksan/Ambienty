import AVFoundation
import QuartzCore

/// Follows one sound's own loudness from a tap on its channel, on the audio thread, and keeps
/// the last few seconds of it, so the background can draw the sound's line as its loudness
/// over time: every blade of a rotor, every wheel knock, every crackle bends it.
/// Measures one sound; `LoudnessMeter` measures the whole mix.
final class EnvelopeMeter {
    struct Reading {
        /// 0...1: where the sound is right now between its quietest and loudest lately.
        /// Stays at 1 for a sound whose loudness doesn't come and go (rain, a tone)
        var presence: Float = 1
    }

    /// Samples per measured slice, about 12 ms: a rotor at 20 beats a second still shows
    private static let block = 512
    /// Slices kept, about 6 seconds
    private static let ringSize = 512
    /// How far behind the newest slice the drawn line ends. Audio arrives in chunks of about
    /// a tenth of a second; drawing a little behind lets the line scroll evenly between them
    private static let delay = 0.15

    // Audio thread only
    private var blockPower: Float = 0
    private var blockCount = 0
    /// Usual level in dB over about a second: a slice is drawn by how far it is from this
    private var usualDB: Float?
    /// Loudness smoothed over a quarter of a second, and the highest and lowest it has been
    /// lately; both ends creep back towards it, so they follow a sound that changes
    private var smoothDB: Float?
    private var highDB: Float = -60
    private var lowDB: Float = -60
    private var pending: [Float] = []

    // Shared, under the lock
    private let lock = NSLock()
    /// Slices as loudness against the usual level: 0 is usual, +1 is 10 dB louder
    private var ring = [Float](repeating: 0, count: ringSize)
    private var written = 0
    private var blocksPerSecond = 86.0
    private var latest = Reading()
    private var stamp: CFTimeInterval = 0

    func process(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData else { return }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return }
        let samples = data[0]
        let rate = Float(buffer.format.sampleRate)
        let blockSeconds = Float(Self.block) / rate
        let usualStep = 1 - exp(-blockSeconds / 1.0)

        pending.removeAll(keepingCapacity: true)
        var totalPower: Float = 0
        for i in 0..<frames {
            let x = samples[i]
            blockPower += x * x
            blockCount += 1
            // Slices run on across buffers, so no audio is skipped and the line keeps time
            guard blockCount == Self.block else { continue }
            totalPower += blockPower
            let db = 10 * log10(blockPower / Float(Self.block) + 1e-12)
            blockPower = 0
            blockCount = 0

            let usual = usualDB ?? db
            pending.append(db > -70 ? min(max((db - usual) / 10, -1.2), 1.2) : 0)
            usualDB = usual + (db - usual) * usualStep
        }
        guard !pending.isEmpty else { return }

        let wholeDB = 10 * log10(totalPower / Float(pending.count * Self.block) + 1e-12)
        let seconds = Float(pending.count) * blockSeconds
        let smooth = smoothDB.map { $0 + (wholeDB - $0) * (1 - exp(-seconds / 0.25)) } ?? wholeDB
        if smoothDB == nil { highDB = smooth; lowDB = smooth }
        smoothDB = smooth
        // 0.4 dB a second: slow enough to hold the range through a wave that takes ten seconds
        highDB = max(smooth, highDB - 0.4 * seconds)
        lowDB = max(min(smooth, lowDB + 0.4 * seconds), highDB - 30)
        let range = highDB - lowDB
        // Under 4 dB the sound is steady and stays fully present; from 10 dB up it comes and goes
        let depth = min(max((range - 4) / 6, 0), 1)
        let place = range > 0.1 ? (smooth - lowDB) / range : 1
        let reading = Reading(presence: 1 - depth * (1 - min(max(place, 0), 1)))

        lock.lock()
        for value in pending {
            ring[written % Self.ringSize] = value
            written += 1
        }
        blocksPerSecond = Double(rate) / Double(Self.block)
        latest = reading
        stamp = CACurrentMediaTime()
        lock.unlock()
    }

    /// Latest reading, or nil when nothing has been measured recently (paused or silent).
    func snapshot() -> Reading? {
        lock.lock()
        defer { lock.unlock() }
        return CACurrentMediaTime() - stamp > 0.3 ? nil : latest
    }

    /// The last `count` slices of loudness, newest first, or nil when nothing has been
    /// measured recently. Between two chunks of audio the newest end keeps moving on by
    /// the clock, so a line drawn from this scrolls evenly instead of in steps.
    func history(count: Int) -> [Float]? {
        lock.lock()
        defer { lock.unlock() }
        let age = CACurrentMediaTime() - stamp
        guard age < 0.3, written > 1 else { return nil }
        let newest = Double(written - 1)
        let head = min(newest + (age - Self.delay) * blocksPerSecond, newest)
        let oldest = Double(max(written - Self.ringSize, 0))
        return (0..<count).map { j in
            let position = head - Double(j)
            guard position >= oldest else { return 0 }
            let index = Int(position)
            let fraction = Float(position - Double(index))
            let a = ring[index % Self.ringSize]
            let b = ring[min(index + 1, written - 1) % Self.ringSize]
            return a + (b - a) * fraction
        }
    }
}
