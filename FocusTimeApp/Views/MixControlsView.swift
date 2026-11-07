import SwiftUI

/// Scrollable content over the visual: empty space, title, playback actions and the mix,
/// built as a List so sound rows get native swipe-to-delete.
struct MixListView: View {
    @ObservedObject var soundPlayer: SoundPlayer
    @ObservedObject var timer: CountdownTimer
    var topSpace: CGFloat
    var bottomSpace: CGFloat
    var title: String
    /// Icon shown above the title
    var icon: String
    /// Tapping the icon picks another one; nil for the user's own mix, whose icon is fixed
    var onIcon: (() -> Void)?
    var onTimer: () -> Void
    var onSave: () -> Void
    /// Set while a saved preset plays: tapping the title renames it
    var onRename: (() -> Void)?
    /// Where the title sits on screen, for the archive animation
    var onTitleFrame: ((CGRect) -> Void)?
    /// Set while a saved preset plays: the Save button turns into Archive
    var onArchive: (() -> Void)?
    /// Hides the title while a copy of the old one flies away from its place
    var isTitleHidden = false
    var onTapBackground: () -> Void
    /// Horizontal drag over the visual, in screen points, while the finger moves
    var onPageDrag: (CGFloat) -> Void
    /// Drag released: translation and predicted end translation
    var onPageDragEnd: (_ translation: CGFloat, _ predicted: CGFloat) -> Void
    /// 0 at rest, 1 once the content has scrolled up far enough
    @Binding var scrollProgress: CGFloat

    /// Whether the current drag is horizontal paging; nil until the direction is clear
    @State private var isPagingDrag: Bool?
    /// Counts taps on Custom's icon or name, each one shakes them
    @State private var headerWiggles = 0

    static let headerHeight: CGFloat = 48 + 16 + 56 + 24
    /// Without sounds the hint sits closer to the title and the bottom
    static let emptyHeaderHeight: CGFloat = 48 + 8 + 28 + 8
    /// Extra height the preset icon adds above the title
    static let iconHeight: CGFloat = 48
    /// Extra height the Archive button adds above the hint of a preset without sounds;
    /// the hint also loses its pull towards the title
    static let emptyArchiveHeight: CGFloat = 8 + 56 + 16
    static let rowHeight: CGFloat = 56
    /// Buttons and the empty-state hint swap without overlapping: the old one goes first
    private static let swapTransition = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.15)),
        removal: .opacity.animation(.easeOut(duration: 0.15)))
    /// Blur of a row that sits at the very bottom edge
    static let maxBottomBlur: CGFloat = 8

    var body: some View {
        List {
            // Empty space above the controls shows the visual; tapping it toggles playback
            Color.clear
                .frame(height: topSpace)
                // Controls glide to their new place as sounds come and go
                .animation(.easeInOut(duration: 0.4), value: topSpace)
                .contentShape(Rectangle())
                .onTapGesture(perform: onTapBackground)
                .simultaneousGesture(pagingDrag)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minY } action: { y in
                    // y is 0 at rest and goes negative as the content scrolls up
                    scrollProgress = min(max(-y / 240, 0), 1)
                }
                .plainListRow()

            header
                // Swiping over the title and buttons switches items too; taps still reach the buttons.
                // The shape makes the gaps between them catch the swipe as well
                .contentShape(Rectangle())
                .modifier(HeaderPaging(drag: pagingDrag, onChanged: onPageDrag, onEnded: onPageDragEnd))
                .plainListRow()

            let sounds = soundPlayer.activeSounds
            ForEach(sounds) { sound in
                // Separators are rows of their own between the sounds, so they stay put
                // while a sound row slides aside for its swipe actions
                if sound != sounds.first {
                    Rectangle()
                        .fill(Color.mixSeparator)
                        .frame(height: 1)
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                SoundVolumeRow(
                    sound: sound,
                    volume: Binding(get: { soundPlayer.volume(of: sound) },
                                    set: { soundPlayer.setVolume($0, for: sound) }),
                    isFirst: sound == sounds.first,
                    isLast: sound == sounds.last,
                    bottomFadeHeight: bottomSpace
                )
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .transition(.opacity)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        withAnimation(.snappy) {
                            soundPlayer.toggle(sound)
                        }
                    } label: {
                        Label("Delete", systemImage: "trash.fill")
                    }
                }
            }

            // Room for the All sounds button, the list scrolls underneath it
            Color.clear
                .frame(height: bottomSpace)
                .plainListRow()
        }
        .listStyle(.plain)
        // Nothing to reveal until there are more sounds than fit above the All sounds button
        .scrollDisabled(soundPlayer.activeSounds.count < 3)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
    }

    /// Horizontal drag that pages between the user's mix and presets.
    /// Global space, because the list itself moves with the drag.
    private var pagingDrag: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .onChanged { value in
                if isPagingDrag == nil {
                    isPagingDrag = abs(value.translation.width) > abs(value.translation.height)
                }
                if isPagingDrag == true { onPageDrag(value.translation.width) }
            }
            .onEnded { value in
                if isPagingDrag == true {
                    onPageDragEnd(value.translation.width, value.predictedEndTranslation.width)
                }
                isPagingDrag = nil
            }
    }

    private var header: some View {
        VStack(spacing: 16) {
            VStack(spacing: 0) {
                Button {
                    if let onIcon { onIcon() } else { headerWiggles += 1 }
                } label: {
                    Image(systemName: icon)
                        // Same size as the title, in a box as tall as its line
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(height: Self.iconHeight)
                        // Switching mixes swaps the icon at once, without a transition
                        .transaction(value: icon) { $0.animation = nil }
                        .contentShape(Rectangle())
                }
                .buttonStyle(HeaderPressStyle(scales: onIcon != nil))
                .accessibilityLabel("Mix icon")
                    .accessibilityAddTraits(onIcon == nil ? [] : .isButton)
                    .accessibilityHint(onIcon == nil ? "" : "Changes the icon")

                Button {
                    if let onRename { onRename() } else { headerWiggles += 1 }
                } label: {
                    Text(title)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(HeaderPressStyle(scales: onRename != nil))
                .accessibilityAddTraits(onRename == nil ? [] : .isButton)
                    .accessibilityHint(onRename == nil ? "" : "Renames the mix")
            }
            // Icon and name vanish at once under the flying copy, and fade back in once it has landed
            .opacity(isTitleHidden ? 0 : 1)
            .animation(isTitleHidden ? nil : .easeIn(duration: 0.25), value: isTitleHidden)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onTitleFrame?($0) }
            // Custom's icon and name can't be changed: a tap shakes them instead
            .keyframeAnimator(initialValue: CGFloat(0), trigger: headerWiggles) { content, x in
                content.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(8, duration: 0.07)
                    CubicKeyframe(-7, duration: 0.09)
                    CubicKeyframe(5, duration: 0.08)
                    CubicKeyframe(-3, duration: 0.07)
                    CubicKeyframe(0, duration: 0.07)
                }
            }

            if soundPlayer.activeSounds.isEmpty {
                // Nothing to play, pause or save yet
                let emptyArchive = onIcon == nil ? nil : onArchive
                VStack(spacing: 16) {
                    // An empty preset can still be archived
                    if let emptyArchive {
                        Button(action: emptyArchive) {
                            HStack(spacing: 8) {
                                Image(systemName: "archivebox.fill")
                                Text("Archive")
                            }
                        }
                        .buttonStyle(PillButtonStyle(horizontalPadding: 20, tint: .archive))
                    }

                    Text("Select any sound")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(height: 28)
                }
                .padding(.top, emptyArchive == nil ? -8 : 0)
                .transition(Self.swapTransition)
            } else {
                HStack(spacing: 6) {
                    Button {
                        soundPlayer.togglePlayback()
                    } label: {
                        Image(systemName: soundPlayer.isPaused ? "play.fill" : "pause.fill")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(PillButtonStyle(isCircle: true, isHighlighted: soundPlayer.isPaused))

                    Button(action: onTimer) {
                        if let remaining = timer.remaining {
                            Text(remaining.timerString)
                                .monospacedDigit()
                                .contentTransition(.numericText(countsDown: true))
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "timer")
                                Text("Timer")
                            }
                        }
                    }
                    .buttonStyle(PillButtonStyle(horizontalPadding: 20,
                                                 tint: timer.remaining == nil ? nil : .timerActive))
                    .animation(.snappy, value: timer.remaining)

                    if let onArchive {
                        archiveButton(action: onArchive)
                    } else {
                        Button("Save", action: onSave)
                            .buttonStyle(PillButtonStyle(horizontalPadding: 24))
                    }
                }
                .transition(Self.swapTransition)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, soundPlayer.activeSounds.isEmpty ? 8 : 24)
    }

    private func archiveButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "archivebox.fill")
        }
        .buttonStyle(PillButtonStyle(isCircle: true, tint: .archive))
        .accessibilityLabel("Archive mix")
    }
}

/// A sound in the mix with a native volume slider; swipe left to delete.
struct SoundVolumeRow: View {
    let sound: Sound
    @Binding var volume: Float
    var isFirst: Bool
    var isLast: Bool
    /// Zone at the bottom of the screen where the row blurs progressively
    var bottomFadeHeight: CGFloat

    /// Mute, normal and maximum volume pull the slider in when it comes close
    private static let magneticPoints: [Float] = [0, 1, SoundPlayer.maxVolume]
    private static let magneticRange: Float = 0.05

    private var snappedPoint: Float? {
        Self.magneticPoints.first { $0 == volume }
    }

    private var magneticVolume: Binding<Float> {
        Binding(get: { volume }, set: { value in
            let point = Self.magneticPoints.first { abs($0 - value) <= Self.magneticRange }
            volume = point ?? value
        })
    }

    var body: some View {
        HStack(spacing: 4) {
            SoundGlyph(sound: sound, size: 16)
                .frame(width: 28)
            Text(sound.name)
                .font(.system(size: 20, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 120, alignment: .leading)
            Slider(value: magneticVolume, in: 0...SoundPlayer.maxVolume)
                .tint(.white)
                // A light tap each time the slider settles on a magnetic point
                .sensoryFeedback(.impact(weight: .light), trigger: snappedPoint) { _, point in point != nil }
        }
        .foregroundStyle(.white)
        // Content of rows sinking into the bottom zone blurs more the deeper they are.
        // The row background and its rounded shape stay sharp, so corners never change
        // and there are no seams between neighbouring rows
        .visualEffect { [bottomFadeHeight] content, proxy in
            let fadeTop = UIScreen.main.bounds.height - bottomFadeHeight
            let depth = min(max((proxy.frame(in: .global).midY - fadeTop) / bottomFadeHeight, 0), 1)
            return content.blur(radius: depth * MixListView.maxBottomBlur)
        }
        // No card behind the rows: they sit straight on the darkened, blurred background
        .frame(height: MixListView.rowHeight)
        .clipShape(shape)
        .contentShape(shape)
    }

    private var shape: UnevenRoundedRectangle {
        let top: CGFloat = isFirst ? 24 : 0, bottom: CGFloat = isLast ? 24 : 0
        return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                      bottomTrailingRadius: bottom, topTrailingRadius: top,
                                      style: .continuous)
    }
}

/// Paging over the title and action buttons. On iOS 18+ a UIKit pan that only starts on
/// sideways movement, so it beats the buttons to a swipe yet leaves taps and vertical
/// scrolling alone; earlier systems fall back to the SwiftUI drag.
private struct HeaderPaging<G: Gesture>: ViewModifier {
    let drag: G
    let onChanged: (CGFloat) -> Void
    let onEnded: (_ translation: CGFloat, _ predicted: CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(SidewaysPan(onChanged: onChanged, onEnded: onEnded))
        } else {
            content.simultaneousGesture(drag)
        }
    }
}

@available(iOS 18.0, *)
private struct SidewaysPan: UIGestureRecognizerRepresentable {
    let onChanged: (CGFloat) -> Void
    let onEnded: (_ translation: CGFloat, _ predicted: CGFloat) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        // Window space: the list moves with the drag, so local translation would feed back on itself
        let dx = recognizer.translation(in: nil).x
        switch recognizer.state {
        case .began, .changed:
            onChanged(dx)
        case .ended, .cancelled:
            // Same lookahead as SwiftUI's predicted end translation
            onEnded(dx, dx + recognizer.velocity(in: nil).x * 0.25)
        default:
            break
        }
    }
}

/// Big glass button at the bottom that opens the full sound library.
struct AllSoundsButton: View {
    static let height: CGFloat = 72
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "music.quarternote.3")
                Text("All sounds")
            }
            .font(.system(size: 24, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 32)
            .frame(height: Self.height)
            .overlay(alignment: .top) {
                Capsule()
                    .fill(.white.opacity(0.3))
                    .blendMode(.plusLighter)
                    .frame(width: 60, height: 4)
                    .padding(.top, 6)
            }
            .glass(in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct PillButtonStyle: ButtonStyle {
    var isCircle = false
    var horizontalPadding: CGFloat = 0
    /// Solid white with a dark label, e.g. the play button while paused
    var isHighlighted = false
    /// Coloured variant: label and background colour, e.g. a running timer
    var tint: PillTint?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(tint?.label ?? (isHighlighted ? .black : .white))
            .frame(width: isCircle ? 56 : nil, height: 56)
            .padding(.horizontal, isCircle ? 0 : horizontalPadding)
            .background(tint?.background ?? .white.opacity(isHighlighted ? 1 : 0.2), in: Capsule())
            // A material here can't see the visual from inside the list, so the visual blurs itself
            // under the button instead
            .modifier(PillBlurReporter())
            .animation(.snappy, value: tint)
            .animation(.snappy, value: isHighlighted)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Where the pill buttons are on screen, so the visual behind them can blur exactly under each one.
@Observable
final class PillFrames {
    var frames: [UUID: CGRect] = [:]
}

extension EnvironmentValues {
    @Entry var pillFrames: PillFrames?
}

/// Reports a pill's frame while it is on screen.
private struct PillBlurReporter: ViewModifier {
    @Environment(\.pillFrames) private var pillFrames
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pillFrames?.frames[id] = $0 }
            .onDisappear { pillFrames?.frames[id] = nil }
    }
}

struct PillTint: Equatable {
    let label: Color
    let background: Color

    // Translucent tints over the blurred background, as in the design
    static let timerActive = PillTint(label: Color(red: 0xfe / 255, green: 0xc0 / 255, blue: 0x4c / 255),
                                      background: Color(red: 0xfe / 255, green: 0xc0 / 255, blue: 0x4c / 255).opacity(0.3))
    static let archive = PillTint(label: Color(red: 0xff / 255, green: 0x7b / 255, blue: 0x7b / 255),
                                  background: Color(red: 0xff / 255, green: 0x7a / 255, blue: 0x7a / 255).opacity(0.3))
}

extension Color {
    static let mixSeparator = Color.white.opacity(0.12)
    /// Elevated sheet background from the design
    static let sheetBackground = Color(red: 0x1c / 255, green: 0x1c / 255, blue: 0x1e / 255)
}

extension View {
    /// Inline title of a sheet, drawn at 17 pt; the navigation title stays for VoiceOver.
    func sheetTitle(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(SheetHeader.titleFont)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }

    /// Liquid Glass on iOS 26, material before that.
    @ViewBuilder
    func glass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
        }
    }

    /// List row without insets, background or separator.
    func plainListRow() -> some View {
        self
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

/// Fonts of sheet headers: 17 pt titles and text buttons, 16 pt icons in buttons.
/// SF Pro, not the app's rounded design, like the system bar.
enum SheetHeader {
    static let titleFont = Font.system(size: 17, weight: .semibold, design: .default)
    static let buttonFont = Font.system(size: 17, weight: .medium, design: .default)
    static let iconSize: CGFloat = 16
}

/// Text button for a sheet header.
struct SheetTextButton: View {
    let title: String
    var action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title).font(SheetHeader.buttonFont)
        }
    }
}

/// Icon button for a sheet header.
struct SheetIconButton: View {
    let systemImage: String
    var role: ButtonRole?
    var action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            // The bar swaps a font for its own glyph size, but keeps a symbol configured up front
            Image(uiImage: UIImage(systemName: systemImage,
                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: SheetHeader.iconSize, weight: .medium))
                  ?? UIImage())
                .renderingMode(.template)
        }
    }
}

/// Close button of a sheet, with the header's icon size.
struct SheetCloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // A plain button, since the system close role draws its own larger glyph
        SheetIconButton(systemImage: "xmark") { dismiss() }
            .accessibilityLabel("Close")
    }
}

/// Mix icon and name in the header: they shrink a little while pressed, if they do anything.
private struct HeaderPressStyle: ButtonStyle {
    var scales: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(scales && configuration.isPressed ? 0.9 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: configuration.isPressed)
    }
}
