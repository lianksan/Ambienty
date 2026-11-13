import Foundation
import Combine

final class CountdownTimer: ObservableObject {
    @Published private(set) var remaining: Int?
    private var timer: Timer?
    var onFinish: (() -> Void)?

    func start(seconds: Int) {
        remaining = seconds
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func add(seconds: Int) {
        if let r = remaining {
            remaining = r + seconds
        }
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        remaining = nil
    }

    private func tick() {
        guard let r = remaining else { return }
        if r <= 1 {
            cancel()
            onFinish?()
        } else {
            remaining = r - 1
        }
    }
}

extension Int {
    /// Remaining time on the timer button: "24m 5s"
    var timerButtonString: String {
        "\(self / 60)m \(self % 60)s"
    }
}
