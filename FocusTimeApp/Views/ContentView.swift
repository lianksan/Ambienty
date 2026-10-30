//
//  ContentView.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI

struct ContentView: View {

    @StateObject private var soundPlayer = SoundPlayer(sounds: allSounds)
    @StateObject private var timer = CountdownTimer()
    @StateObject private var presets = PresetStore()
    @State private var isAllSoundsPresented = false
    @State private var isTimerPresented = false
    @State private var isSavePresented = false
    @State private var isSettingsPresented = false
    @State private var timerSheetHeight: CGFloat = 240
    @AppStorage(SettingsKey.visualStyle) private var visualStyle = VisualStyle.sand
    @State private var presetName = ""
    /// Archived preset name flying from the title into the settings icon
    @State private var flyingTitle: FlyingTitle?
    @State private var titleFrame: CGRect = .zero
    @State private var settingsFrame: CGRect = .zero
    @State private var archiveCount = 0
    /// Preset being renamed from the title
    @State private var renamingPreset: Preset?
    /// Preset whose icon is being picked from the title
    @State private var iconPickingPreset: Preset?
    /// Only the visual stays on screen
    @State private var isAmbientMode = false
    @State private var listGeneration = 0
    @State private var scrollProgress: CGFloat = 0
    /// The user's own mix, kept while a preset plays so it can be switched back to
    @State private var customMix: [String: Float] = [:]
    /// The preset that plays and receives edits to the mix; nil is the user's own mix (Custom)
    @State private var selectedPresetID: UUID?
    /// The Presets button shows page dots while the user swipes between items
    @State private var isPaging = false
    /// Width of the Presets pill, so the menu's tap area follows it as its content swaps
    @State private var presetsPillWidth: CGFloat = 140
    @State private var pagingReset: Task<Void, Never>?
    /// Horizontal offset of the controls while paging between items
    @State private var pageOffset: CGFloat = 0
    @State private var isSwitchingPage = false
    @Namespace private var transition

    private static let bottomBlurRadius: CGFloat = 8
    /// How far the controls slide when switching between Custom and presets
    private static let pageTravel: CGFloat = 120
    /// Sounds that fit above the All sounds button before the block stops growing
    private static let rowsAboveButton = 3
    /// All sounds button: distance from the bottom edge and gap above it to the sound block
    /// How far the header and the All sounds button slide when entering fullscreen
    private static let moveOutDistance: CGFloat = 40
    /// Entering fullscreen eases in, coming back eases out
    private static let enterAnimation = Animation.easeIn(duration: 0.15)
    private static let exitAnimation = Animation.easeOut(duration: 0.15)
    private static let buttonBottomPadding: CGFloat = 28
    private static let buttonTopGap: CGFloat = 28
    /// Space under the sound block: edge → button → gap
    private static let bottomSpace = buttonBottomPadding + AllSoundsButton.height + buttonTopGap
    /// The blur and fade cover exactly the area from the bottom edge up to the block
    private static let bottomFadeHeight = bottomSpace

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                // The visual steps back as the controls scroll up over it
                SandFieldView(player: soundPlayer, style: visualStyle)
                    // Soft blur towards the bottom under the controls, light enough to keep the patterns
                    .layerEffect(ShaderLibrary.progressiveBlur(.boundingRect,
                                                               .float(0.45),
                                                               .float(isAmbientMode ? 0 : Self.bottomBlurRadius)),
                                 maxSampleOffset: CGSize(width: Self.bottomBlurRadius, height: Self.bottomBlurRadius))
                    .blur(radius: isAmbientMode ? 0 : scrollProgress * 18)
                    .overlay(Color.black.opacity(isAmbientMode ? 0 : scrollProgress * 0.5))
                    .background(.black)
                    .ignoresSafeArea()
                    .onTapGesture(perform: enterAmbientMode)

                controls

                header
                    // Leaves upwards in fullscreen mode, mirroring the All sounds button
                    .modifier(MoveOut(isOut: isAmbientMode, distance: -Self.moveOutDistance))
                    .allowsHitTesting(!isAmbientMode)

                if let flyingTitle {
                    FlyingTitleView(title: flyingTitle, target: settingsFrame)
                }

                if isAmbientMode {
                    // Any tap or swipe brings the controls back
                    Color.clear
                        .contentShape(Rectangle())
                        .ignoresSafeArea()
                        .onTapGesture(perform: exitAmbientMode)
                        .gesture(DragGesture(minimumDistance: 10).onEnded { _ in exitAmbientMode() })
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $isSettingsPresented) {
                SettingsView(presets: presets)
            }
            .sheet(isPresented: $isAllSoundsPresented) {
                AllSoundsSheet(soundPlayer: soundPlayer)
                    .presentationDetents([.large])
                    // Opaque: glass would re-blur the live visual behind it on every frame
                    .presentationBackground(Color.sheetBackground)
                    .zoomTransition(from: "allSounds", in: transition)
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $isTimerPresented) {
                TimerSheet(timer: timer, contentHeight: $timerSheetHeight)
                    // Sized to its content plus the navigation bar; it changes when the timer starts or stops
                    .presentationDetents([.height(timerSheetHeight + TimerSheet.barHeight)])
                    .presentationDragIndicator(.visible)
            }
            .alert("Save preset", isPresented: $isSavePresented) {
                TextField("Name", text: $presetName)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    let name = presetName.trimmingCharacters(in: .whitespaces)
                    let preset = presets.add(name: name.isEmpty ? defaultPresetName : name,
                                             volumes: soundPlayer.currentVolumes)
                    // From now on edits go to the new preset
                    selectedPresetID = preset.id
                }
            } message: {
                Text(soundPlayer.activeSounds.map(\.name).joined(separator: " · "))
            }
            .alert("Rename preset",
                   isPresented: Binding(get: { renamingPreset != nil }, set: { if !$0 { renamingPreset = nil } })) {
                TextField("Name", text: $presetName)
                Button("Cancel", role: .cancel) {}
                Button("Rename") {
                    let name = presetName.trimmingCharacters(in: .whitespaces)
                    if let preset = renamingPreset, !name.isEmpty {
                        presets.rename(preset, to: name)
                    }
                }
            }
        }
        .statusBarHidden(isAmbientMode)
        .onChange(of: soundPlayer.currentVolumes) { _, volumes in
            // Any change to the mix is saved to whatever is selected
            if let preset = currentPreset {
                presets.update(preset, volumes: volumes)
            } else {
                customMix = volumes
            }
        }
        .task {
            soundPlayer.playRandom()
        }
        .onAppear {
            timer.onFinish = {
                if !soundPlayer.isPaused {
                    soundPlayer.pause()
                }
            }
        }
        .sheet(item: $iconPickingPreset) { preset in
            PresetIconPicker(selection: preset.symbol) { icon in
                withAnimation(.snappy) {
                    presets.setIcon(icon, for: preset)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var controls: some View {
        ZStack(alignment: .bottom) {
            // Light enough that the patterns still read through it
            Scrim(height: 426, solidFrom: 0.5, opacity: 0.6, blur: 0)
                .opacity(isAmbientMode ? 0 : 1)

            GeometryReader { proxy in
                // Pinned to the bottom, the block grows upwards for the first sounds only;
                // further ones extend below the All sounds button and are reached by scrolling
                let visibleRows = min(soundPlayer.activeSounds.count, Self.rowsAboveButton)
                let header = visibleRows == 0
                    ? MixListView.emptyHeaderHeight + (currentPreset == nil ? 0 : MixListView.emptyArchiveHeight)
                    : MixListView.headerHeight
                let iconHeight = currentPreset == nil ? 0 : MixListView.iconHeight
                let content = header + iconHeight + MixListView.rowHeight * CGFloat(visibleRows) + CGFloat(max(visibleRows - 1, 0))
                let topSpace = proxy.size.height - content - Self.bottomSpace
                MixListView(soundPlayer: soundPlayer,
                            timer: timer,
                            topSpace: topSpace,
                            bottomSpace: Self.bottomSpace,
                            title: title,
                            icon: currentPreset?.symbol,
                            onIcon: { iconPickingPreset = currentPreset },
                            onTimer: { isTimerPresented = true },
                            onSave: {
                                presetName = ""
                                isSavePresented = true
                            },
                            onRename: currentPreset.map { preset in
                                {
                                    presetName = preset.name
                                    renamingPreset = preset
                                }
                            },
                            onTitleFrame: { titleFrame = $0 },
                            // Kept while the archived name flies off, so Save doesn't flash in its place
                            onArchive: currentPreset.map { preset in { archive(preset) } }
                                ?? (flyingTitle != nil ? {} : nil),
                            isTitleHidden: flyingTitle.map { $0.phase != .gone } ?? false,
                            onTapBackground: enterAmbientMode,
                            onPageDrag: pageDragChanged,
                            onPageDragEnd: { dx, predicted in
                                pageDragEnded(dx, predicted: predicted, width: proxy.size.width)
                            },
                            scrollProgress: $scrollProgress)
                    // A fresh list per fullscreen visit: it is rebuilt while invisible and comes
                    // back in its resting state, sounds pinned to the bottom
                    .id(listGeneration)
                    .offset(x: pageOffset)
                    // Fully faded by the time it has travelled the paging distance
                    .opacity(1 - min(abs(pageOffset) / Self.pageTravel, 1))
                    // Content fades towards the bottom edge, but never disappears completely
                    .mask(
                        LinearGradient(stops: [.init(color: .black, location: 0),
                                               .init(color: .black, location: 1 - Self.bottomFadeHeight / proxy.size.height),
                                               .init(color: .black.opacity(0.3), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    )
            }
            // Full screen height, so hiding the status bar never re-lays the list out
            .ignoresSafeArea()
            // The sounds only fade; the All sounds button below also slides down
            .modifier(FadeOut(isOut: isAmbientMode))

            // Content under the button stays visible, blurred and dimmed more towards the edge
            Scrim(height: Self.bottomFadeHeight, solidFrom: 1, opacity: 0.35, blur: 0)
                .opacity(isAmbientMode ? 0 : 1)

            AllSoundsButton {
                isAllSoundsPresented = true
            }
            // Offset applied first: the zoom source renders the button itself and would ignore it
            .modifier(MoveOut(isOut: isAmbientMode, distance: Self.moveOutDistance))
            .zoomSource(id: "allSounds", in: transition)
            .padding(.bottom, Self.buttonBottomPadding)
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private var header: some View {
        HStack {
            Button(action: enterAmbientMode) {
                Image(systemName: "arrow.down.left.and.arrow.up.right")
                    .headerIcon()
            }
            .buttonStyle(.plain)
            Spacer()
            selectMenu
            Spacer()
            Button {
                isSettingsPresented = true
            } label: {
                Image(systemName: "gearshape")
                    // Nudges when an archived preset lands in it
                    .symbolEffect(.bounce, value: archiveCount)
                    .headerIcon()
            }
            .buttonStyle(.plain)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { settingsFrame = $0 }
        }
        .padding(.horizontal, 16)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func enterAmbientMode() {
        withAnimation(Self.enterAnimation) {
            isAmbientMode = true
        } completion: {
            listGeneration += 1
            scrollProgress = 0
        }
    }

    private func exitAmbientMode() {
        withAnimation(Self.exitAnimation) { isAmbientMode = false }
    }

    /// What is playing: the user's mix or one of the saved presets.
    private var selectMenu: some View {
        Menu {
            Section {
                Button {
                    select(index: 0, paging: false)
                } label: {
                    if currentIndex == 0 {
                        Label("Custom", systemImage: "checkmark")
                    } else {
                        Text("Custom")
                    }
                }
            }
            Section {
                ForEach(Array(presets.presets.enumerated()), id: \.element.id) { offset, preset in
                    Button {
                        select(index: offset + 1, paging: false)
                    } label: {
                        if offset + 1 == currentIndex {
                            Label(preset.name, systemImage: "checkmark")
                        } else {
                            Text(preset.name)
                        }
                        Text(preset.summary.isEmpty ? "No sounds" : preset.summary)
                    }
                }
            }
            Section {
                Button(action: createPreset) {
                    Label("Create preset", systemImage: "plus")
                }
            }
        } label: {
            // The menu only provides the tap area; the visible pill sits behind it, because
            // a menu label is redrawn by the system without SwiftUI animations
            Color.clear
                .frame(width: presetsPillWidth, height: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background { presetsPill }
    }

    private var presetsPill: some View {
        ZStack {
            if isPaging {
                PageDots(count: presets.presets.count + 1, current: currentIndex)
                    .transition(.blurReplace)
            } else {
                HStack(spacing: 6) {
                    Text("Presets")
                        .font(.system(size: 20, weight: .semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                }
                .transition(.blurReplace)
            }
        }
        .foregroundStyle(.white)
        // Own width, whatever space the menu's tap area happens to offer
        .fixedSize()
        .padding(.horizontal, 20)
        .frame(height: 44)
        .glass(in: Capsule())
        .fixedSize()
        .animation(.smooth(duration: 0.3), value: isPaging)
        .animation(.smooth(duration: 0.3), value: currentIndex)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { presetsPillWidth = $0 }
    }

    /// Items to switch between: 0 is the user's mix, then the presets in order.
    private var currentIndex: Int {
        guard let preset = currentPreset,
              let offset = presets.presets.firstIndex(where: { $0.id == preset.id }) else { return 0 }
        return offset + 1
    }

    private func pageDragChanged(_ dx: CGFloat) {
        guard !isSwitchingPage else { return }
        showPageDots()
        let target = currentIndex + (dx < 0 ? 1 : -1)
        let canMove = target >= 0 && target <= presets.presets.count
        // Nothing further that way: resist like a rubber band
        // Follows the finger at half speed, and resists like a rubber band when there's nothing that way
        pageOffset = canMove ? dx * 0.5 : dx * 0.15
    }

    private func pageDragEnded(_ dx: CGFloat, predicted: CGFloat, width: CGFloat) {
        guard !isSwitchingPage else { return }
        let target = currentIndex + (dx < 0 ? 1 : -1)
        let canMove = target >= 0 && target <= presets.presets.count
        guard canMove, abs(dx) > 80 || abs(predicted) > width / 2 else {
            withAnimation(.snappy) { pageOffset = 0 }
            return
        }
        // Slide the current item out, switch, and bring the next one in from the other side
        isSwitchingPage = true
        let exit = dx < 0 ? -Self.pageTravel : Self.pageTravel
        withAnimation(.easeIn(duration: 0.16)) {
            pageOffset = exit
        } completion: {
            select(index: target, paging: true)
            pageOffset = -exit
            withAnimation(.snappy(duration: 0.35)) {
                pageOffset = 0
            } completion: {
                isSwitchingPage = false
            }
        }
    }

    private func select(index: Int, paging: Bool) {
        let index = min(max(index, 0), presets.presets.count)
        guard index != currentIndex else {
            if paging { showPageDots() }
            return
        }
        if index == 0 {
            selectedPresetID = nil
            let mix = allSounds.compactMap { sound in customMix[sound.id].map { (sound: sound, volume: $0) } }
            soundPlayer.apply(mix, startPlaying: !paging)
        } else {
            let preset = presets.presets[index - 1]
            selectedPresetID = preset.id
            soundPlayer.apply(preset.sounds, startPlaying: !paging)
        }
        if paging { showPageDots() }
    }

    /// Starts an empty preset and opens All sounds to fill it.
    private func createPreset() {
        let preset = presets.add(name: defaultPresetName, volumes: [:])
        // Selected first, so emptying the mix below goes to the new preset, not the user's own
        selectedPresetID = preset.id
        withAnimation(.easeInOut(duration: 0.4)) {
            soundPlayer.clear()
        }
        isAllSoundsPresented = true
    }

    private func showPageDots() {
        isPaging = true
        pagingReset?.cancel()
        pagingReset = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            isPaging = false
        }
    }

    /// Archives the preset while its name flies off into the settings icon.
    private func archive(_ preset: Preset) {
        flyingTitle = FlyingTitle(text: preset.name, from: titleFrame)
        // No animation here: the flying copy covers the title as it switches
        selectedPresetID = nil
        presets.archive(preset)
        // The preset's sounds go with it: their rows fade away and they stop
        withAnimation(.easeInOut(duration: 0.4)) {
            soundPlayer.clear()
        }
        withAnimation(.easeInOut(duration: 0.5)) {
            flyingTitle?.phase = .landed
        } completion: {
            archiveCount += 1
            withAnimation(.easeOut(duration: 0.15)) {
                flyingTitle?.phase = .gone
            } completion: {
                flyingTitle = nil
            }
        }
    }

    private var currentPreset: Preset? {
        presets.presets.first { $0.id == selectedPresetID }
    }

    private var title: String {
        currentPreset?.name ?? "Custom"
    }

    private var defaultPresetName: String {
        "Mix \(presets.presets.count + 1)"
    }
}

/// Pagination dots for the Presets button. Shows a window around the current item
/// when there are more items than fit.
private struct PageDots: View {
    let count: Int
    let current: Int
    private let maxVisible = 9

    var body: some View {
        let first = min(max(current - maxVisible / 2, 0), max(count - maxVisible, 0))
        let visible = first..<min(first + maxVisible, count)
        HStack(spacing: 8) {
            ForEach(visible, id: \.self) { index in
                Circle()
                    .fill(.white.opacity(index == current ? 1 : 0.35))
                    // Edge dots shrink when the list continues beyond them
                    .frame(width: dotSize(index, visible: visible), height: dotSize(index, visible: visible))
            }
        }
        .frame(minWidth: 44)
    }

    private func dotSize(_ index: Int, visible: Range<Int>) -> CGFloat {
        let continuesBefore = index == visible.lowerBound && visible.lowerBound > 0
        let continuesAfter = index == visible.upperBound - 1 && visible.upperBound < count
        return continuesBefore || continuesAfter ? 5 : 8
    }
}

struct FlyingTitle {
    enum Phase { case start, landed, gone }
    let text: String
    let from: CGRect
    var phase = Phase.start
}

/// Copy of the title that travels to `target`, shrinking and fading on the way.
private struct FlyingTitleView: View {
    let title: FlyingTitle
    let target: CGRect

    var body: some View {
        let isAway = title.phase != .start
        let point = isAway ? CGPoint(x: target.midX, y: target.midY)
                           : CGPoint(x: title.from.midX, y: title.from.midY)
        Text(title.text)
            .font(.system(size: 40, weight: .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .fixedSize()
            // Shrinks and blurs on the way, then vanishes into the icon
            .scaleEffect(isAway ? 0.15 : 1)
            .blur(radius: isAway ? 6 : 0)
            .opacity(title.phase == .gone ? 0 : 1)
            .position(point)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

/// Slides content by `distance` (positive is down) and fades it out, for fullscreen mode.
private struct MoveOut: ViewModifier {
    let isOut: Bool
    let distance: CGFloat

    func body(content: Content) -> some View {
        content
            .offset(y: isOut ? distance : 0)
            .opacity(isOut ? 0 : 1)
    }
}

/// Fades content out after layout, so a list inside is never re-laid out mid-animation.
/// (Not for Liquid Glass: the system renders glass separately and ignores these effects.)
private struct FadeOut: ViewModifier {
    let isOut: Bool

    func body(content: Content) -> some View {
        content.visualEffect { [isOut] effect, _ in
            effect.opacity(isOut ? 0 : 1)
        }
    }
}

private extension View {
    /// Round glass button look used in the header.
    func headerIcon() -> some View {
        self
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .glass(in: Circle())
    }
}

extension View {
    /// Marks the view a zoom transition grows out of (iOS 18+).
    @ViewBuilder
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    /// Presents the view by zooming out of a `zoomSource` with the same id (iOS 18+).
    @ViewBuilder
    func zoomTransition(from id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

/// Darkens and softens the bottom of the screen so content over the visual stays readable.
private struct Scrim: View {
    let height: CGFloat
    /// Point of the gradient (0...1 from its top) where it reaches full `opacity`
    let solidFrom: CGFloat
    let opacity: Double
    /// Strength of the progressive blur at the bottom edge, 0...1
    let blur: CGFloat

    var body: some View {
        ZStack {
            if blur > 0 {
                ProgressiveBlur(maxIntensity: blur)
            }
            Rectangle()
                .fill(.black.opacity(opacity))
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                             .init(color: .black, location: solidFrom)],
                                     startPoint: .top, endPoint: .bottom))
        }
        .frame(height: height)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

#Preview {
    ContentView()
}

/// Grid of icons for a preset; picking one applies it and closes the sheet,
/// the dice button applies a random one and keeps it open.
private struct PresetIconPicker: View {
    @State var selection: String
    var onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                    ForEach(Preset.icons, id: \.self) { icon in
                        Button {
                            onPick(icon)
                            dismiss()
                        } label: {
                            Image(systemName: icon)
                                .font(.system(size: 24, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                // Only the current icon gets a tile
                                .background {
                                    if icon == selection {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(.white.opacity(0.2))
                                            .strokeBorder(.white, lineWidth: 2)
                                    }
                                }
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(icon)
                        .accessibilityAddTraits(icon == selection ? .isSelected : [])
                    }
                }
                .padding(16)
            }
            .navigationTitle("Иконка пресета")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if #available(iOS 26.0, *) {
                        Button(role: .close) { dismiss() }
                    } else {
                        Button("Done") { dismiss() }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        guard let icon = Preset.icons.filter({ $0 != selection }).randomElement() else { return }
                        selection = icon
                        onPick(icon)
                    } label: {
                        Image(systemName: "dice")
                    }
                    .accessibilityLabel("Random icon")
                }
            }
        }
    }
}
