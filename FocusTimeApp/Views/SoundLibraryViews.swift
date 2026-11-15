import SwiftUI
import WrappingHStack

/// Full sound library. Tap a sound to add it to the mix, tap again to step through its
/// stages or take it out. Sounds without audio yet are drawn dashed and do nothing.
struct AllSoundsSheet: View {
    @ObservedObject var soundPlayer: SoundPlayer
    /// The "Sounds" block of the iPad sidebar rather than a sheet: a header with Clear, then the
    /// list at full height, scrolled by the sidebar itself
    var isPanel = false
    /// What Clear removed, until something new plays
    @State private var clearedMix: [(sound: Sound, volume: Float)]?
    /// Whether the cleared mix was playing; Undo brings a paused mix back paused
    @State private var wasPlayingBeforeClear = true

    var body: some View {
        if isPanel {
            VStack(spacing: 0) {
                HStack {
                    Text("Sounds")
                        .font(MixListView.titleFont)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if clearedMix != nil {
                        Button(action: undoClear) {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                        }
                        .accessibilityLabel("Undo clear")
                    } else {
                        Button("Clear", action: clear)
                            .disabled(soundPlayer.activeSounds.isEmpty)
                    }
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(.primary)
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 4)
                soundsContent
            }
            .onChange(of: soundPlayer.activeSounds) { _, sounds in
                if !sounds.isEmpty { withAnimation { clearedMix = nil } }
            }
        } else {
            sheet
        }
    }

    private func clear() {
        let mix = soundPlayer.activeSounds.map { (sound: $0, volume: soundPlayer.volume(of: $0)) }
        wasPlayingBeforeClear = !soundPlayer.isPaused
        withAnimation(.snappy) { soundPlayer.clear() }
        withAnimation { clearedMix = mix }
    }

    private func undoClear() {
        guard let mix = clearedMix else { return }
        withAnimation(.snappy) { soundPlayer.apply(mix, startPlaying: wasPlayingBeforeClear) }
    }

    private var sheet: some View {
        NavigationStack {
            sounds
                .sheetTitle("All sounds")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        SheetCloseButton()
                    }
                    // Clear and Undo are separate items, so the toolbar swaps them with its own
                    // standard transition instead of morphing one label into the other
                    if clearedMix != nil {
                        ToolbarItem(id: "undo", placement: .topBarTrailing) {
                            SheetIconButton(systemImage: "arrow.uturn.backward", action: undoClear)
                                .accessibilityLabel("Undo clear")
                        }
                    } else {
                        ToolbarItem(id: "clear", placement: .topBarTrailing) {
                            SheetTextButton("Clear", action: clear)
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

    private var sounds: some View {
        ScrollView(.vertical, showsIndicators: false) {
            soundsContent
        }
    }

    private var soundsContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            let groups = allGroups
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                // Divider wherever the kind of sound changes between neighbours
                if index > 0, category(of: groups[index - 1])?.id != category(of: group)?.id {
                    Rectangle()
                        .fill(Color(.separator))
                        .frame(height: 1)
                        .padding(.horizontal, 16)
                }
                groupView(group)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 28)
    }

    private func groupView(_ group: SoundGroup) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if let icon = group.icon {
                    Image(systemName: icon)
                        .font(.callout)
                }
                Text(group.title)
                    .font(.title3.weight(.semibold))
            }
            .padding(.horizontal, 16)

            if let subtitle = group.subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            }

            // Every group wraps onto as many lines as it needs
            WrappingHStack(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 4) {
                chips(group)
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
        }
        .foregroundStyle(.primary)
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
                        .font(.callout)
                }
                Text(sound.name)
                    .font(.body)
                if sound.stages > 0 {
                    StageDots(count: sound.stages, current: isActive ? stage : nil)
                        .opacity(isActive ? 1 : (sound.isAvailable ? 0.4 : 0.3))
                }
            }
            .foregroundStyle(isActive ? Color.black : .primary)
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
            if shape == .capsule {
                Capsule().strokeBorder(Color(.quaternarySystemFill), lineWidth: 1)
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color(.quaternarySystemFill), lineWidth: 1)
            }
        } else {
            chipShape.fill(isActive ? Color.white : Color(.quaternarySystemFill))
        }
    }
}

/// Dots showing which variation of a sound plays, two to a column, columns side by side.
private struct StageDots: View {
    let count: Int
    let current: Int?

    var body: some View {
        HStack(alignment: .top, spacing: 2) {
            ForEach(Array(stride(from: 0, to: count, by: 2)), id: \.self) { first in
                VStack(spacing: 4) {
                    ForEach(first..<min(first + 2, count), id: \.self) { index in
                        Circle()
                            .fill(index == current ? AnyShapeStyle(.foreground) : AnyShapeStyle(.clear))
                            .strokeBorder(.foreground, lineWidth: 1)
                            .frame(width: 4, height: 4)
                    }
                }
            }
        }
        .frame(height: 12)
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
    /// Room for two rows of duration chips, which is also enough for the countdown and its chips
    private static let optionsHeight: CGFloat = 56 * 2 + 6 + 8

    var body: some View {
        NavigationStack {
            content
                .sheetTitle("Sleep timer")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        SheetCloseButton()
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        if timer.remaining != nil {
                            SheetTextButton("Cancel") {
                                withAnimation(.snappy) { timer.cancel() }
                            }
                        }
                    }
                }
        }
    }

    private var content: some View {
        VStack(spacing: 16) {
            if let remaining = timer.remaining {
                Text(remaining.spelledDuration)
                    .font(.largeTitle.bold())
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: remaining)
                chips(extensions) { timer.add(seconds: $0) }
            } else {
                chips(durations) { seconds in
                    withAnimation(.snappy) { timer.start(seconds: seconds) }
                }
            }
        }
        // Both states get the same height, so the sheet doesn't jump when the timer starts or stops
        .frame(height: Self.optionsHeight)
        .foregroundStyle(.primary)
        .padding(.horizontal, 20)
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
            .font(.title3.weight(.semibold))
            .foregroundStyle(tint?.label ?? .primary)
            .frame(height: 56)
            .padding(.horizontal, 20)
            .background(tint?.background ?? Color(.tertiarySystemFill), in: Capsule())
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

/// Small icon of a sound for lists: its own symbol, or its group's for generated sounds that have none.
struct SoundGlyph: View {
    let sound: Sound

    var body: some View {
        Image(systemName: sound.icon ?? group(of: sound)?.icon ?? "speaker.wave.2.fill")
            .font(.callout)
    }
}
