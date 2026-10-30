import SwiftUI
import WrappingHStack

/// Full sound library. Tap a sound to add it to the mix, tap again to step through its
/// stages or take it out. Sounds without audio yet are drawn dashed and do nothing.
struct AllSoundsSheet: View {
    @ObservedObject var soundPlayer: SoundPlayer
    @Environment(\.dismiss) private var dismiss
    /// Thunder over rain; there is no thunder audio yet, so it is only a switch for now
    @AppStorage("thunder") private var isThunderOn = false
    /// What Clear removed, until something new plays
    @State private var clearedMix: [(sound: Sound, volume: Float)]?

    var body: some View {
        NavigationStack {
            sounds
                .navigationTitle("All sounds")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        closeButton
                    }
                    // Clear and Undo are separate items, so the toolbar swaps them with its own
                    // standard transition instead of morphing one label into the other
                    if let mix = clearedMix {
                        ToolbarItem(id: "undo", placement: .topBarTrailing) {
                            Button {
                                withAnimation(.snappy) { soundPlayer.apply(mix) }
                            } label: {
                                Image(systemName: "arrow.uturn.backward")
                            }
                            .accessibilityLabel("Undo clear")
                        }
                    } else {
                        ToolbarItem(id: "clear", placement: .topBarTrailing) {
                            Button("Clear") {
                                let mix = soundPlayer.activeSounds.map { (sound: $0, volume: soundPlayer.volume(of: $0)) }
                                withAnimation(.snappy) { soundPlayer.clear() }
                                withAnimation { clearedMix = mix }
                            }
                            .disabled(soundPlayer.activeSounds.isEmpty)
                        }
                    }
                }
                .onChange(of: soundPlayer.activeSounds) { _, sounds in
                    // Once anything plays again the cleared mix can't come back
                    if !sounds.isEmpty { withAnimation { clearedMix = nil } }
                }
        }
    }

    @ViewBuilder
    private var closeButton: some View {
        if #available(iOS 26.0, *) {
            Button(role: .close) { dismiss() }
        } else {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
            }
        }
    }

    private var sounds: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 28) {
                let groups = allGroups
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    // Divider wherever the kind of sound changes between neighbours
                    if index > 0, category(of: groups[index - 1])?.id != category(of: group)?.id {
                        Rectangle()
                            .fill(.white.opacity(0.1))
                            .frame(height: 1)
                            .padding(.horizontal, 16)
                    }
                    groupView(group)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
    }

    private func groupView(_ group: SoundGroup) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                if let icon = group.icon {
                    Image(systemName: icon)
                }
                Text(group.title)
            }
            .font(.system(size: 24, weight: .semibold))
            .padding(.horizontal, 16)

            if group.scrollsHorizontally {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) { chips(group) }
                        .padding(.horizontal, 16)
                }
            } else {
                WrappingHStack(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 4) {
                    chips(group)
                }
                .padding(.horizontal, 16)
            }

            if group.id == "rain" {
                thunderToggle(enabled: group.sounds.contains(where: soundPlayer.isActive))
                    .padding(.horizontal, 16)
            }
        }
        .foregroundStyle(.white)
    }

    private func chips(_ group: SoundGroup) -> some View {
        ForEach(group.sounds) { sound in
            SoundChip(sound: sound,
                      shape: group.isExclusive ? .rounded : .capsule,
                      isActive: soundPlayer.isActive(sound),
                      stage: soundPlayer.stage(of: sound)) {
                withAnimation(.snappy) { soundPlayer.select(sound) }
            }
        }
    }

    private func thunderToggle(enabled: Bool) -> some View {
        Toggle(isOn: $isThunderOn) {
            Label("Thunder", systemImage: "bolt.fill")
                .font(.system(size: 20, weight: .medium))
        }
        .fixedSize()
        .padding(.vertical, 8)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
    }
}

/// A sound in the library.
private struct SoundChip: View {
    enum Shape { case capsule, rounded }

    let sound: Sound
    let shape: Shape
    let isActive: Bool
    let stage: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let icon = sound.icon {
                    Image(systemName: icon)
                }
                Text(sound.name)
                if sound.stages > 0 {
                    StageDots(count: sound.stages, current: isActive ? stage : nil)
                        .opacity(isActive ? 1 : 0.4)
                }
            }
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(isActive ? Color(white: 0.07) : .white)
            .opacity(sound.isAvailable ? 1 : 0.7)
            .frame(height: 44)
            .padding(.horizontal, 12)
            .background { background }
            .contentShape(chipShape)
        }
        .buttonStyle(.plain)
        .disabled(!sound.isAvailable)
        .accessibilityValue(sound.isAvailable ? (isActive ? "Playing" : "") : "Coming soon")
    }

    private var chipShape: AnyShape {
        shape == .capsule ? AnyShape(Capsule()) : AnyShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    @ViewBuilder
    private var background: some View {
        if !sound.isAvailable {
            chipShape.stroke(.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        } else {
            chipShape.fill(isActive ? Color.white : .white.opacity(0.05))
        }
    }
}

/// Vertical dots showing which variation of a sound plays.
private struct StageDots: View {
    let count: Int
    let current: Int?

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index == current ? AnyShapeStyle(.foreground) : AnyShapeStyle(.clear))
                    .strokeBorder(.foreground, lineWidth: 1)
                    .frame(width: 4, height: 4)
            }
        }
        .padding(.leading, 2)
    }
}

/// Sleep timer: pick a duration, or extend / cancel the running one.
struct TimerSheet: View {
    @ObservedObject var timer: CountdownTimer
    /// Height of the content, so the sheet can size itself to it
    @Binding var contentHeight: CGFloat

    private let durations: [(String, Int)] = [
        ("5m", 5 * 60), ("10m", 10 * 60), ("15m", 15 * 60), ("30m", 30 * 60),
        ("1h", 60 * 60), ("3h", 3 * 60 * 60), ("5h", 5 * 60 * 60)
    ]
    private let extensions: [(String, Int)] = [("+5m", 5 * 60), ("+15m", 15 * 60), ("+30m", 30 * 60)]

    @Environment(\.dismiss) private var dismiss

    /// Space the sheet adds for its navigation bar, beyond what the system already reserves
    static let barHeight: CGFloat = 36

    var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        if #available(iOS 26.0, *) {
                            Button(role: .close) { dismiss() }
                        } else {
                            Button { dismiss() } label: { Image(systemName: "xmark") }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        if timer.remaining != nil {
                            Button(role: .destructive) {
                                withAnimation(.snappy) { timer.cancel() }
                            } label: {
                                Text("Cancel")
                                    .foregroundStyle(.red)
                            }
                            .tint(.red)
                        }
                    }
                }
        }
    }

    private var content: some View {
        VStack(spacing: 16) {
            if let remaining = timer.remaining {
                VStack(spacing: 4) {
                    Text("Will be stopped in")
                        .font(.system(size: 24, weight: .semibold))
                    Text(remaining.spelledDuration)
                        .font(.system(size: 44, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.snappy, value: remaining)
                }
                chips(extensions) { timer.add(seconds: $0) }
            } else {
                Text("Stop playing after")
                    .font(.system(size: 24, weight: .semibold))
                chips(durations) { seconds in
                    withAnimation(.snappy) { timer.start(seconds: seconds) }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        // The sheet keeps ~18 pt of its own below the content, so the top gets that much
        // more padding; the visible space above and below then comes out equal
        .padding(.top, 26)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func chips(_ options: [(String, Int)], action: @escaping (Int) -> Void) -> some View {
        WrappingHStack(alignment: .center, horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(options, id: \.1) { option in
                Button(option.0) { action(option.1) }
                    .buttonStyle(TimerChipStyle())
            }
        }
    }
}

/// Rounded chip of the timer sheet.
private struct TimerChipStyle: ButtonStyle {
    var tint: PillTint?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(tint?.label ?? .white)
            .frame(height: 56)
            .padding(.horizontal, 20)
            .background(tint?.background ?? .white.opacity(0.05), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension Int {
    /// Duration as "2h 15m 13s", leaving out leading zero units.
    var spelledDuration: String {
        let h = self / 3600, m = (self % 3600) / 60, s = self % 60
        if h > 0 { return "\(h)h \(m)m \(s)s" }
        if m > 0 { return "\(m)m \(s)s" }
        return "\(s)s"
    }
}

// MARK: - Sounds

/// Small icon of a sound for lists: its symbol, or a dot in its colour.
struct SoundGlyph: View {
    let sound: Sound
    let size: CGFloat

    var body: some View {
        if let icon = sound.icon {
            Image(systemName: icon)
                .font(.system(size: size * 0.9, weight: .semibold))
        } else {
            Circle()
                .fill(sound.tint)
                .frame(width: size, height: size)
        }
    }
}
