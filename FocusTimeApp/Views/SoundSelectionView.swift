import SwiftUI
import WrappingHStack

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void
    var onRemove: (() -> Void)? = nil
    @EnvironmentObject private var resourceManager: OnDemandResourceManager
    @EnvironmentObject private var soundPlayer: SoundPlayer
    @State private var dashPhase: CGFloat = 0

    var body: some View {
        Button(action: buttonAction) {
            HStack(spacing: 8) {
                if let icon = sound.icon {
                    Image(systemName: icon)
                } else if let color = sound.circleColor {
                    Circle()
                        .stroke(Color.black.opacity(isSelected ? 0.1 : 0.0), lineWidth: 3)
                        .fill(color)
                        .frame(width: 12, height: 12)
                }
                Text(sound.name)
            }
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(isSelected ? .black : .white)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(backgroundColor)
            .cornerRadius(40)
            .overlay(borderOverlay)
        } 
        .contextMenu {
            VStack {
                HStack(spacing: 8) {
                    Button {
                        adjustVolume(-0.05)
                    } label: {
                        Image(systemName: "minus")
                    }
                    Text("\(Int(soundPlayer.volume(for: sound) * 100))%")
                        .monospacedDigit()
                        .frame(width: 44)
                    Button {
                        adjustVolume(0.05)
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                Slider(value: Binding(
                    get: { Double(soundPlayer.volume(for: sound)) },
                    set: { soundPlayer.setVolume(Float($0), for: sound) }
                ), in: 0...1)
                if resourceManager.state(for: sound) == .downloaded {
                    Button("Remove", role: .destructive) {
                        resourceManager.removeResources(for: sound)
                        onRemove?()
                    }
                }
            }
        }
    }

    private var backgroundColor: Color {
        let state = resourceManager.state(for: sound)
        if state == .notDownloaded || state == .downloading {
            return Color.clear
        }
        return isSelected ? Color.white : Color.white.opacity(0.05)
    }

    private var borderOverlay: some View {
        let state = resourceManager.state(for: sound)
        return Group {
            if state == .notDownloaded {
                RoundedRectangle(cornerRadius: 40)
                    .stroke(style: StrokeStyle(lineWidth: 2, dash: [8, 4], dashPhase: dashPhase))
                    .foregroundColor(.white.opacity(0.3))
                    .onAppear {
                        if state == .downloading {
                            withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                                dashPhase -= 12
                            }
                        }
                    }
            } else if state == .downloading {
                RoundedRectangle(cornerRadius: 40)
                    .stroke(style: StrokeStyle(lineWidth: 2, dash: [12, 4], dashPhase: dashPhase))
                    .foregroundColor(.white.opacity(0.7))
                    .onAppear {
                        if state == .downloading {
                            withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                                dashPhase -= 12
                            }
                        }
                    }
            }
        }
    }

    private func buttonAction() {
        let state = resourceManager.state(for: sound)
        switch state {
        case .bundled, .downloaded:
            action()
        case .notDownloaded:
            resourceManager.requestResources(for: sound) { success in
                if success { action() }
            }
        case .downloading:
            break
        }
    }

    private func adjustVolume(_ delta: Float) {
        let current = soundPlayer.volume(for: sound)
        let newValue = min(max(current + delta, 0), 1)
        soundPlayer.setVolume(newValue, for: sound)
    }
}

struct SoundGroupView: View {
    let group: SoundGroup
    @Binding var selectedSound: Sound?
    let onSelect: (Sound) -> Void
    let onRemove: (Sound) -> Void
    @EnvironmentObject private var resourceManager: OnDemandResourceManager
    @EnvironmentObject private var soundPlayer: SoundPlayer
    
    @State private var refresh = false

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 0) {
                Text(group.title)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.bottom, 14)
                    .padding(.top, 40)
                
                WrappingHStack(alignment: .center) {
                    ForEach(group.sounds) { sound in
                        SoundButton(sound: sound,
                                    isSelected: sound == selectedSound) {
                            selectedSound = sound
                            onSelect(sound)
                        } onRemove: {
                            onRemove(sound)
                        }
                                    .environmentObject(resourceManager)
                                    .environmentObject(soundPlayer)
                    }
                }
            }
#if DEBUG
            ODRDebugPanel(sounds: group.sounds, resourceManager: resourceManager)
#endif
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            refresh.toggle()
        }
    }
}

struct SoundSelectionView: View {
    let groups: [SoundGroup]
    @Binding var selectedSound: Sound?
    var onSelect: (Sound) -> Void
    var onRemove: (Sound) -> Void
    @EnvironmentObject private var resourceManager: OnDemandResourceManager
    @EnvironmentObject private var soundPlayer: SoundPlayer

    var body: some View {
        ZStack {
            Color(red: 21/255, green: 21/255, blue: 21/255).ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    Color.clear
                        .frame(width: 16, height: 16)
                    ForEach(groups, id: \.id) { group in
                        SoundGroupView(group: group,
                                       selectedSound: $selectedSound,
                                       onSelect: onSelect,
                                       onRemove: onRemove)
                            .environmentObject(resourceManager)
                            .environmentObject(soundPlayer)
                    }
                    Color.clear
                        .frame(width: 32, height: 32)
                    Link(destination: URL(string: "https://buymeacoffee.com/lenkevich")!) {
                        HStack(spacing: 4) {
                            Text("Support the Developer")
                            Image(systemName: "arrow.up.forward")
                        }
                        .padding(.vertical, 12)
                        .font(.system(size: 16, weight: .regular))
                        .underline(true, color: .white.opacity(0.7))
                        .foregroundStyle(.white)
                        .opacity(0.7)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.horizontal, 20)
            }
        }
    }
}

#Preview {
    let manager = OnDemandResourceManager(sounds: allSounds)
    SoundSelectionView(groups: appSoundGroups, selectedSound: .constant(nil), onSelect: { _ in }, onRemove: { _ in })
        .environmentObject(manager)
        .environmentObject(SoundPlayer(sounds: allSounds, resourceManager: manager))
}
