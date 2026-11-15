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
    @State private var isSettingsPresented = false
    @State private var timerSheetHeight: CGFloat = 240
    /// Archived preset icon and name flying from the header into the archive button
    @State private var flyingTitle: FlyingTitle?
    @State private var titleFrame: CGRect = .zero
    /// Pill buttons on screen; the background blurs under each of them
    @State private var pillFrames = PillFrames()
    @State private var settingsFrame: CGRect = .zero
    @State private var archiveCount = 0
    /// Name and icon being edited: of a new preset (Save) or of the playing one (its icon or title)
    @State private var presetEdit: PresetEdit?
    /// Everything but the background is hidden
    @State private var isAmbientMode = false
    @State private var listGeneration = 0
    @State private var scrollProgress: CGFloat = 0
    /// Bottom of the header buttons on screen; the extended block starts under them
    @State private var headerBottom: CGFloat = 100
    /// The user's own mix, kept while a preset plays so it can be switched back to
    @State private var customMix: [String: Float] = [:]
    /// The preset that plays and receives edits to the mix; nil is the user's own mix (Custom)
    @State private var selectedPresetID: UUID?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// iPad: whether the sidebar is open
    @State private var sidebarColumn = NavigationSplitViewVisibility.all
    /// The Presets button shows page dots while the user swipes between items
    @State private var isPaging = false
    /// Width of the Presets pill, so the menu's tap area follows it as its content swaps
    @State private var pagingReset: Task<Void, Never>?
    /// Horizontal offset of the controls while paging between items
    @State private var pageOffset: CGFloat = 0
    @State private var isSwitchingPage = false

    /// Widest the mix's title, buttons and sounds get: on iPad they keep to a centred column
    /// the width of a large phone, and the nebula has the rest of the screen
    static let columnWidth: CGFloat = 520
    /// How far the controls slide when switching between Custom and presets
    private static let pageTravel: CGFloat = 120
    /// Sounds that fit above the All sounds button before the block stops growing
    private static let phoneRowsAboveButton = 3
    private static let padRowsAboveButton = 5
    private var rowsAboveButton: Int { hasSidebar ? Self.padRowsAboveButton : Self.phoneRowsAboveButton }
    /// All sounds button: distance from the bottom edge and gap above it to the sound block
    /// How far the header and the All sounds button slide when entering fullscreen
    private static let moveOutDistance: CGFloat = 40
    /// Entering fullscreen eases in, coming back eases out
    private static let enterAnimation = Animation.easeIn(duration: 0.15)
    private static let exitAnimation = Animation.easeOut(duration: 0.15)
    /// Gap between the header buttons and the extended block
    private static let extendedGap: CGFloat = 32
    private static let buttonBottomPadding: CGFloat = 28
    private static let buttonTopGap: CGFloat = 20
    /// Space under the sound block: edge → button → gap
    private static let phoneBottomSpace = buttonBottomPadding + AllSoundsButton.height + buttonTopGap
    /// On iPad the sounds are in the sidebar, so only a margin is left below the main block
    private static let padBottomSpace: CGFloat = 104
    /// The blur and fade cover exactly the area from the bottom edge up to the block
    private var bottomSpace: CGFloat { hasSidebar ? Self.padBottomSpace : Self.phoneBottomSpace }
    private var bottomFadeHeight: CGFloat { bottomSpace }
    /// The iPad card is taller than the content by the room its bar and rounded top need
    private var timerSheetPadHeight: CGFloat { timerSheetHeight + TimerSheet.barHeight + 80 }

    var body: some View {
        Group {
            if hasSidebar {
                // The system's own sidebar: dark and solid, closes with its own button, and its
                // width can be dragged; the main screen takes the rest
                NavigationSplitView(columnVisibility: sidebarVisibility) {
                    sidebar
                } detail: {
                    mainStack
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                mainStack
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
    }

    /// The main screen; on iPad the mixes and sounds panels float over it
    private var mainStack: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                NebulaBackground(meter: soundPlayer.meter, isPaused: soundPlayer.isPaused,
                                 sounds: soundPlayer.activeSounds, volumes: soundPlayer.volumes,
                                 envelopes: soundPlayer.envelopes,
                                 // The background fills the screen, so the pills' global frames are its own coordinates
                                 glassFrames: isAmbientMode ? [] : Array(pillFrames.frames.values))
                    // The nebula steps back as the sounds scroll up over it
                    .blur(radius: isAmbientMode ? 0 : scrollProgress * 18)
                    .overlay(Color.black.opacity(isAmbientMode ? 0 : scrollProgress * 0.5))
                    .background(.black)
                    // On iPad the sky stays within the detail column, so it re-centres as the sidebar comes and goes
                    .ignoresSafeArea(edges: hasSidebar ? .vertical : .all)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: enterAmbientMode)

                controls
                    .environment(\.pillFrames, pillFrames)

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
            // The keyboard only ever shows over a sheet (naming a mix): without this the whole
            // screen re-lays out on every frame of its slide
            .ignoresSafeArea(.keyboard)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: Binding(get: { !hasSidebar && isSettingsPresented },
                                                        set: { if !hasSidebar { isSettingsPresented = $0 } })) {
                SettingsView(presets: presets)
            }
            // On iPad the archive covers the whole window, the sidebar too
            .fullScreenCover(isPresented: Binding(get: { hasSidebar && isSettingsPresented },
                                                  set: { if hasSidebar { isSettingsPresented = $0 } })) {
                NavigationStack {
                    SettingsView(presets: presets, isModal: true)
                }
            }
            // On iPhone the full library is a native sheet over everything
            .sheet(isPresented: Binding(get: { !hasSidebar && isAllSoundsPresented },
                                        set: { if !hasSidebar { isAllSoundsPresented = $0 } })) {
                AllSoundsSheet(soundPlayer: soundPlayer)
                    .presentationDetents([.large])
                    // On iPad the large page size, so the library isn't squeezed into a small form
                    .presentationSizing(.page)
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $isTimerPresented) {
                TimerSheet(timer: timer, contentHeight: $timerSheetHeight)
                    // iPad's fitted sheet takes the width and height of what is measured inside,
                    // which is only a sliver; give it a card of its own size
                    .frame(minWidth: hasSidebar ? 460 : nil, minHeight: hasSidebar ? timerSheetPadHeight : nil)
                    // Sized to its content plus the navigation bar; it changes when the timer starts or stops
                    .presentationDetents([.height(hasSidebar ? timerSheetPadHeight : timerSheetHeight + TimerSheet.barHeight)])
                    // On iPad, where detents don't apply, a card the size of its content
                    .presentationSizing(.fitted)
                    .presentationDragIndicator(.visible)
                    // Solid like the full-height sheets, not glass
                    .presentationBackground(Color.sheetBackground)
            }
            .sheet(item: $presetEdit) { edit in
                PresetEditor(edit: edit, defaultName: defaultPresetName) { name, icon in
                    withAnimation(.snappy) {
                        if let preset = edit.preset {
                            presets.rename(preset, to: name)
                            presets.setIcon(icon, for: preset)
                        } else {
                            let preset = presets.add(name: name, volumes: soundPlayer.currentVolumes)
                            presets.setIcon(icon, for: preset)
                            // From now on edits go to the new preset
                            selectedPresetID = preset.id
                        }
                    }
                }
                .presentationDetents([.large])
                .presentationSizing(.page)
                .presentationDragIndicator(.visible)
                .presentationBackground(Color.sheetBackground)
            }
        }
    }

    private var controls: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { proxy in
                // Pinned to the bottom, the block grows upwards for the first sounds only;
                // further ones extend below the All sounds button and are reached by scrolling
                let visibleRows = min(soundPlayer.activeSounds.count, rowsAboveButton)
                let header = visibleRows == 0
                    ? MixListView.emptyHeaderHeight + (currentPreset == nil ? 0 : MixListView.emptyArchiveHeight)
                    : MixListView.headerHeight
                let height = { (rows: Int) -> CGFloat in
                    header + MixListView.iconHeight + MixListView.rowHeight * CGFloat(rows) + CGFloat(max(rows - 1, 0))
                }
                let topSpace = proxy.size.height - height(visibleRows) - bottomSpace
                MixListView(soundPlayer: soundPlayer,
                            timer: timer,
                            topSpace: topSpace,
                            bottomSpace: bottomSpace,
                            title: title,
                            icon: currentPreset?.symbol ?? Preset.customIcon,
                            onIcon: currentPreset.map { preset in { presetEdit = PresetEdit(preset: preset) } },
                            onTimer: { isTimerPresented = true },
                            onSave: { presetEdit = PresetEdit(preset: nil) },
                            onRename: currentPreset.map { preset in
                                { presetEdit = PresetEdit(preset: preset) }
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
                            extendedTop: headerBottom + Self.extendedGap,
                            contentHeight: height(soundPlayer.activeSounds.count),
                            viewportHeight: proxy.size.height,
                            scrollProgress: $scrollProgress)
                    .frame(maxWidth: Self.columnWidth)
                    .frame(maxWidth: .infinity)
                    // A fresh list per fullscreen visit: it is rebuilt while invisible and comes
                    // back in its resting state, sounds pinned to the bottom
                    .id(listGeneration)
                    .offset(x: pageOffset)
                    // Fully faded by the time it has travelled the paging distance
                    .opacity(1 - min(abs(pageOffset) / Self.pageTravel, 1))
                    // Content fades towards the bottom edge, but never disappears completely
                    .mask(
                        LinearGradient(stops: [.init(color: .black, location: 0),
                                               .init(color: .black, location: 1 - bottomFadeHeight / proxy.size.height),
                                               .init(color: .black.opacity(0.3), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                    )
            }
            // Full screen height, so hiding the status bar never re-lays the list out.
            // Not sideways: next to the iPad sidebar the column centres in the space that's left
            .ignoresSafeArea(edges: .vertical)
            // The sounds only fade; the All sounds button below also slides down
            .modifier(FadeOut(isOut: isAmbientMode))

            if !hasSidebar {
                AllSoundsButton {
                    isAllSoundsPresented = true
                }
                .modifier(MoveOut(isOut: isAmbientMode, distance: Self.moveOutDistance))
                .padding(.bottom, Self.buttonBottomPadding)
                .ignoresSafeArea(edges: .bottom)
            }

        }
    }

    private var header: some View {
        HStack {
            if hasSidebar && sidebarColumn == .detailOnly {
                Button {
                    withAnimation { sidebarColumn = .all }
                } label: {
                    Image(systemName: "sidebar.leading")
                        .headerIcon()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show sidebar")
            }
            Button(action: enterAmbientMode) {
                Image(systemName: "arrow.down.left.and.arrow.up.right")
                    .headerIcon()
            }
            .buttonStyle(.plain)
            Spacer()
            // On iPad the mixes are in the sidebar
            if !hasSidebar {
                selectMenu
                Spacer()
            }
            Button {
                isSettingsPresented = true
            } label: {
                Image(systemName: "archivebox")
                    // Nudges when an archived preset lands in it
                    .symbolEffect(.bounce, value: archiveCount)
                    .headerIcon()
            }
            .buttonStyle(.plain)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { settingsFrame = $0 }
        }
        .padding(.horizontal, 16)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { y in
            // Not while it slides away for fullscreen
            if !isAmbientMode { headerBottom = y }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func enterAmbientMode() {
        withAnimation(Self.enterAnimation) {
            isAmbientMode = true
        } completion: {
            listGeneration += 1
        }
    }

    private func exitAmbientMode() {
        withAnimation(Self.exitAnimation) { isAmbientMode = false }
    }

    /// What is playing: the user's mix or one of the saved presets.
    private var selectMenu: some View {
        Menu {
            // Pickers give the system checkmark and keep its column for every row, selected or not;
            // two of them, so the menu draws its divider between Custom and the saved mixes
            Picker("Custom", selection: mixSelection) {
                Button {} label: {
                    Text("Custom")
                    Text(menuSummary(of: customSounds))
                    Image(systemName: Preset.customIcon)
                }
                .tag(0)
            }
            .pickerStyle(.inline)
            Picker("Mixes", selection: mixSelection) {
                ForEach(Array(presets.presets.enumerated()), id: \.element.id) { offset, preset in
                    Button {} label: {
                        // Every row gets its icon, so they line up in one column with Create mix's plus
                        Text(preset.name)
                        Text(menuSummary(of: preset.sounds.map(\.sound)))
                        Image(systemName: preset.symbol)
                    }
                    .tag(offset + 1)
                }
            }
            .pickerStyle(.inline)
            Section {
                Button(action: createPreset) {
                    Label("Create mix", systemImage: "plus")
                }
            }
        } label: {
            presetsPill
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // Glass on the menu itself, so the menu grows out of the pill instead of covering it
        .glass(in: Capsule())
    }

    /// A full-width iPad window has a sidebar for the mixes and a panel for the sounds; on iPhone,
    /// and in a narrow iPad window, they stay in the Mixes menu at the top and a sheet
    private var hasSidebar: Bool { horizontalSizeClass == .regular }

    /// Fullscreen mode closes the sidebar and gives it back after, as it was
    private var sidebarVisibility: Binding<NavigationSplitViewVisibility> {
        Binding(get: { isAmbientMode ? .detailOnly : sidebarColumn },
                set: { if !isAmbientMode { sidebarColumn = $0 } })
    }

    /// Mixes on top, then every sound, in one scrolling column on a solid dark ground
    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                MixSidebar(presets: presets.presets,
                           customSounds: customSounds,
                           selection: mixSelection,
                           onCreate: createPreset,
                           onEdit: { presetEdit = PresetEdit(preset: $0) })
                AllSoundsSheet(soundPlayer: soundPlayer, isPanel: true)
                    .padding(.top, 36)
            }
            .padding(.horizontal, 14)
        }
        .scrollIndicators(.hidden)
        .background(Color.sheetBackground.ignoresSafeArea())
        .containerBackground(Color.sheetBackground, for: .navigationSplitView)
        // The bar only carries the system's button that closes the sidebar
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationSplitViewColumnWidth(min: 280, ideal: 340, max: 480)
    }

    /// Index of what plays, as the menu's pickers read and set it
    private var mixSelection: Binding<Int> {
        Binding(get: { currentIndex }, set: { select(index: $0, paging: false) })
    }

    private var presetsPill: some View {
        ZStack {
            if isPaging {
                PageDots(count: presets.presets.count + 1, current: currentIndex)
                    .transition(.blurReplace)
            } else {
                HStack(spacing: 4) {
                    Text("Mixes")
                        .font(.headline)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                }
                .transition(.blurReplace)
            }
        }
        .foregroundStyle(.primary)
        // Own width, whatever space the menu's tap area happens to offer
        .fixedSize()
        .padding(.horizontal, 16)
        .frame(height: 44)
        .fixedSize()
        .animation(.smooth(duration: 0.3), value: isPaging)
        .animation(.smooth(duration: 0.3), value: currentIndex)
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
        flyingTitle = FlyingTitle(text: preset.name, icon: preset.symbol, from: titleFrame)
        let index = presets.presets.firstIndex { $0.id == preset.id } ?? 0
        let wasPlaying = !soundPlayer.isPaused
        presets.archive(preset)
        // On to the mix that takes its place, or the one before it if it was the last;
        // Custom only once no saved mixes are left.
        // No animation on the selection: the flying copy covers the title as it switches
        let remaining = presets.presets
        let mix: [(sound: Sound, volume: Float)]
        if remaining.isEmpty {
            selectedPresetID = nil
            mix = allSounds.compactMap { sound in customMix[sound.id].map { (sound: sound, volume: $0) } }
        } else {
            let next = remaining[min(index, remaining.count - 1)]
            selectedPresetID = next.id
            mix = next.sounds
        }
        // The archived sounds' rows fade away as the next mix's come in
        withAnimation(.easeInOut(duration: 0.4)) {
            soundPlayer.apply(mix, startPlaying: wasPlaying)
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

    /// Sounds of the user's own mix, in library order
    private var customSounds: [Sound] {
        allSounds.filter { customMix[$0.id] != nil }
    }

    /// Sound names for a menu row, cut to one line with "N more"
    private func menuSummary(of sounds: [Sound]) -> String {
        guard !sounds.isEmpty else { return "No sounds" }
        let names = sounds.map(\.name)
        let font = UIFont.preferredFont(forTextStyle: .subheadline)
        func fits(_ text: String) -> Bool {
            (text as NSString).size(withAttributes: [.font: font]).width <= Self.menuSubtitleWidth
        }
        let all = names.joined(separator: " · ")
        if fits(all) { return all }
        // As many names as fit next to the count of the rest; at least one
        for count in stride(from: names.count - 1, through: 1, by: -1) {
            let text = names.prefix(count).joined(separator: " · ") + " · \(names.count - count) more"
            if fits(text) || count == 1 { return text }
        }
        return all
    }

    /// Room for a subtitle in a menu row, between the checkmark and icon columns
    private static let menuSubtitleWidth: CGFloat = 150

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
                    .fill(index == current ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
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
    let icon: String
    /// Frame of the icon and name together
    let from: CGRect
    var phase = Phase.start
}

/// Copy of the icon and title that travels to `target`, shrinking and fading on the way.
private struct FlyingTitleView: View {
    let title: FlyingTitle
    /// Archive button, in global space
    let target: CGRect

    var body: some View {
        GeometryReader { proxy in
            // The frames are global; this view may start further right, next to a sidebar
            let origin = proxy.frame(in: .global).origin
            let isAway = title.phase != .start
            let point = isAway ? CGPoint(x: target.midX, y: target.midY)
                               : CGPoint(x: title.from.midX, y: title.from.midY)
            VStack(spacing: 0) {
                Image(systemName: title.icon)
                    .frame(height: MixListView.iconHeight)
                Text(title.text)
                    .lineLimit(1)
            }
            .font(MixListView.titleFont)
            .foregroundStyle(.primary)
            .fixedSize()
            // Shrinks and blurs on the way, then vanishes into the icon
            .scaleEffect(isAway ? 0.15 : 1)
            .blur(radius: isAway ? 6 : 0)
            .opacity(title.phase == .gone ? 0 : 1)
            .position(x: point.x - origin.x, y: point.y - origin.y)
        }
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
            .font(.headline)
            .foregroundStyle(.primary)
            .frame(width: 44, height: 44)
            .glass(in: Circle())
    }
}

#Preview {
    ContentView()
}

/// Grid of icons for a preset; picking one applies it and closes the sheet,
/// and so does the dice button with a random one.
/// What the name-and-icon sheet edits.
private struct PresetEdit: Identifiable {
    let id = UUID()
    /// The preset to change; nil saves the current mix as a new one
    var preset: Preset?
}

/// Name and icon of a preset in one sheet: both at the top, as large as on the main screen,
/// with every icon to pick from below. Nothing is saved until the button in the corner.
private struct PresetEditor: View {
    let edit: PresetEdit
    /// Used when the name is left empty, and shown as the field's placeholder
    let defaultName: String
    var onDone: (_ name: String, _ icon: String) -> Void

    @State private var name: String
    @State private var icon: String
    /// Where the cursor is in the name
    @State private var cursor: TextSelection?
    @FocusState private var isNameFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(edit: PresetEdit, defaultName: String, onDone: @escaping (_ name: String, _ icon: String) -> Void) {
        self.edit = edit
        self.defaultName = defaultName
        self.onDone = onDone
        _name = State(initialValue: edit.preset?.name ?? "")
        _icon = State(initialValue: edit.preset?.symbol ?? Preset.defaultIcon)
    }

    /// What the preset would be called if it were saved now
    private var resolvedName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? (edit.preset?.name ?? defaultName) : trimmed
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 0) {
                        Image(systemName: icon)
                            // Same size as the name, in a box as tall as its line, as on the main screen
                            .font(MixListView.titleFont)
                            .frame(height: MixListView.iconHeight)
                            // 3.5 times the system's pace: picking through icons shouldn't lag behind the taps
                            .contentTransition(.symbolEffect(.replace, options: .speed(3.5)))
                            .accessibilityLabel("Mix icon")
                        TextField(edit.preset?.name ?? defaultName, text: $name, selection: $cursor)
                            .font(MixListView.titleFont)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.6)
                            .submitLabel(.done)
                            .focused($isNameFocused)
                            .onSubmit(finish)
                            .accessibilityLabel("Name")
                    }
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(Preset.iconSections, id: \.title) { section in
                            // Grouped as before, without the group's name above
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 4) {
                                ForEach(section.icons, id: \.self) { icon in
                                    iconButton(icon)
                                }
                            }
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel(section.title)
                        }
                    }
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            // Scrolling down to the icons puts the keyboard away
            .scrollDismissesKeyboard(.immediately)
            .sheetTitle(edit.preset == nil ? "Save mix" : "Edit mix")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    SheetCloseButton()
                }
                ToolbarItem(placement: .confirmationAction) {
                    SheetTextButton(edit.preset == nil ? "Save" : "Done", action: finish)
                }
            }
        }
        // Opens ready to type, with the cursor after the last letter of the name
        .onAppear {
            cursor = TextSelection(insertionPoint: name.endIndex)
            isNameFocused = true
        }
    }

    private func finish() {
        onDone(resolvedName, icon)
        dismiss()
    }

    private func iconButton(_ icon: String) -> some View {
        let isSelected = icon == self.icon
        return Button {
            self.icon = icon
        } label: {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(isSelected ? Color.black : .primary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(isSelected ? Color.white : Color(.quaternarySystemFill),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The Mixes block of the iPad sidebar: the user's own mix, a divider, the saved mixes, a divider
/// and a button for a new one. A check marks what plays; picking another plays it, like the Mixes
/// menu on iPhone.
private struct MixSidebar: View {
    let presets: [Preset]
    let customSounds: [Sound]
    /// 0 is the user's own mix, then the presets in order
    @Binding var selection: Int
    var onCreate: () -> Void
    var onEdit: (Preset) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Mixes")
                .font(MixListView.titleFont)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .accessibilityAddTraits(.isHeader)

            row(index: 0, icon: Preset.customIcon, name: "Custom", sounds: customSounds)
            divider
            ForEach(Array(presets.enumerated()), id: \.element.id) { offset, preset in
                row(index: offset + 1, icon: preset.symbol, name: preset.name, sounds: preset.sounds.map(\.sound))
                    .contextMenu {
                        Button {
                            onEdit(preset)
                        } label: {
                            Label("Edit name and icon", systemImage: "pencil")
                        }
                    }
            }
            divider
            Button(action: onCreate) {
                Label("Create mix", systemImage: "plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.mixSeparator)
            .frame(height: 1)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
    }

    private func row(index: Int, icon: String, name: String, sounds: [Sound]) -> some View {
        Button {
            selection = index
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                    Text(sounds.isEmpty ? "No sounds" : sounds.map(\.name).joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if selection == index {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            // A soft light behind what plays
            .background(selection == index ? Color(.quaternarySystemFill) : .clear,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
    }
}
