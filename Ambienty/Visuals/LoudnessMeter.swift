import AVFoundation
import Accelerate
import QuartzCore

/// Overall loudness of the mix, measured from an engine tap on the audio thread and read from the
/// main thread. It allocates nothing: one RMS per channel per buffer.
final class LoudnessMeter {
    private let lock = NSLock()
    private var latest: Float = 0
    private var stamp: CFTimeInterval = 0

    func process(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData else { return }
        let frames = vDSP_Length(buffer.frameLength)
        let channels = Int(buffer.format.channelCount)
        guard frames > 0, channels > 0 else { return }

        var power: Float = 0
        for c in 0..<channels {
            var rms: Float = 0
            vDSP_rmsqv(data[c], 1, &rms, frames)
            power += rms * rms
        }
        let db = 10 * log10(power / Float(channels) + 1e-18)
        let loudness = min(max((db + 50) / 40, 0), 1)

        lock.lock()
        latest = loudness
        stamp = CACurrentMediaTime()
        lock.unlock()
    }

    /// 0...1, or nil when nothing has been measured recently (paused or silent).
    func snapshot() -> Float? {
        lock.lock()
        defer { lock.unlock() }
        return CACurrentMediaTime() - stamp > 0.3 ? nil : latest
    }
}
