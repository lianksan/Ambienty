import SwiftUI

/// Blur over whatever is behind it, fading in from nothing at the top to `maxIntensity`
/// of a system material at the bottom.
struct ProgressiveBlur: View {
    /// How much of the material shows at the bottom edge, 0...1
    var maxIntensity: CGFloat

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .mask(
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: .black.opacity(maxIntensity), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            )
            .allowsHitTesting(false)
    }
}
