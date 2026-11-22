#if os(macOS)
import SwiftUI
import AppKit
import WrappingHStack

enum MacWindow {
    static let main = "main"
}

/// What the menu bar shows: the countdown while the timer runs, the app's icon otherwise.
struct MenuBarLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        if let remaining = model.timer.remaining {
            Text(remaining.clockString)
                .monospacedDigit()
        } else {
            Image(systemName: "waveform")
        }
    }
}

/// The menu bar's panel: previous mix, play or pause, next mix, the sleep timer, and a way back
/// to the full window. Nothing else.
struct MenuBarControls: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 2) {
                Image(systemName: model.icon)
                    .font(.system(size: 37))
                Text(model.title)
                    .font(.system(size: 22, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(.primary)

            transport
            timerSection

            Divider()

            Button(action: openFullApp) {
                Label("Open the app", systemImage: "macwindow")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(MenuBarRowStyle())
        }
        .padding(16)
        .frame(width: 280)
    }

    private var transport: some View {
        HStack(spacing: 12) {
            Button { model.step(by: -1) } label: {
                Image(systemName: "backward.fill")
            }
            .buttonStyle(PillButtonStyle(isCircle: true))
            .accessibilityLabel("Previous mix")

            Button { model.soundPlayer.togglePlayback() } label: {
                Image(systemName: model.soundPlayer.isPaused ? "play.fill" : "pause.fill")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PillButtonStyle(isCircle: true, isHighlighted: model.soundPlayer.isPaused))
            .disabled(model.soundPlayer.activeSounds.isEmpty)
            .accessibilityLabel(model.soundPlayer.isPaused ? "Play" : "Pause")

            Button { model.step(by: 1) } label: {
                Image(systemName: "forward.fill")
            }
            .buttonStyle(PillButtonStyle(isCircle: true))
            .accessibilityLabel("Next mix")
        }
    }

    @ViewBuilder
    private var timerSection: some View {
        VStack(spacing: 10) {
            if let remaining = model.timer.remaining {
                ZStack(alignment: .trailing) {
                    sleepTimerLabel
                        .frame(maxWidth: .infinity)
                    Button("Cancel") {
                        withAnimation(.snappy) { model.timer.cancel() }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(PillTint.timerActive.label)
                }
                .font(.subheadline)
                Text(remaining.spelledDuration)
                    .font(.title.bold())
                    .monospacedDigit()
                    .foregroundStyle(PillTint.timerActive.label)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: remaining)
                chips(TimerSheet.extensionOptions) { model.timer.add(seconds: $0) }
            } else {
                sleepTimerLabel
                    .font(.subheadline)
                    .frame(maxWidth: .infinity)
                chips(TimerSheet.durationOptions) { seconds in
                    withAnimation(.snappy) { model.timer.start(seconds: seconds) }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Icon and text sit closer than a Label's default gap
    private var sleepTimerLabel: some View {
        HStack(spacing: 3) {
            Image(systemName: "timer")
            Text("Sleep timer")
        }
        .foregroundStyle(.secondary)
    }

    private func chips(_ options: [(String, Int)], action: @escaping (Int) -> Void) -> some View {
        WrappingHStack(alignment: .center, horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(options, id: \.1) { option in
                Button(option.0) { action(option.1) }
                    .buttonStyle(MenuChipStyle())
            }
        }
    }

    private func openFullApp() {
        openWindow(id: MacWindow.main)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct MenuChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .foregroundStyle(.primary)
            .frame(height: 32)
            .padding(.horizontal, 12)
            .background(Color.fillTertiary, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct MenuBarRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.vertical, 8)
            .background(Color.fillQuaternary.opacity(configuration.isPressed ? 2 : 1),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
    }
}
#endif
