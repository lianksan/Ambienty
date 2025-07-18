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
    var timerString: String {
        let h = self / 3600
        let m = (self % 3600) / 60
        let s = self % 60
        
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        } else {
            return String(format: "%d:%02d", m, s)
        }
    }
}
