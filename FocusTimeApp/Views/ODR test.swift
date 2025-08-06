import SwiftUI

struct ODRDebugPanel: View {
    let sounds: [Sound]
    let resourceManager: OnDemandResourceManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("🎛 ODR Debug Panel")
                .font(.headline)
            ForEach(sounds, id: \.id) { sound in
                HStack {
                    Text(sound.name)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(stateLabel(for: sound))
                        .foregroundColor(color(for: sound))
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(color(for: sound).opacity(0.2))
                        .cornerRadius(6)
                }
            }
        }
        .padding()
        .background(Color.black.opacity(0.05))
        .cornerRadius(12)
        .padding()
    }

    private func stateLabel(for sound: Sound) -> String {
        switch resourceManager.state(for: sound) {
        case .bundled: return "Bundled"
        case .notDownloaded: return "Not Downloaded"
        case .downloading: return "Downloading..."
        case .downloaded: return "Downloaded"
        }
    }

    private func color(for sound: Sound) -> Color {
        switch resourceManager.state(for: sound) {
        case .bundled: return .blue
        case .notDownloaded: return .red
        case .downloading: return .orange
        case .downloaded: return .green
        }
    }
}
