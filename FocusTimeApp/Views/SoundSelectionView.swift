import SwiftUI
import WrappingHStack

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: {
            ButtonFeedbackManager.shared.play()
            action()
        }) {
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
            .background(isSelected ? Color.white : Color.white.opacity(0.05))
            .cornerRadius(40)
        }
    }
}

struct SoundGroupView: View {
    let group: SoundGroup
    @Binding var selectedSound: Sound?
    let onSelect: (Sound) -> Void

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
                        }
                    }
                }
            }
        }
    }
}

struct SoundSelectionView: View {
    let groups: [SoundGroup]
    @Binding var selectedSound: Sound?
    var onSelect: (Sound) -> Void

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
                                       onSelect: onSelect)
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
    SoundSelectionView(groups: appSoundGroups, selectedSound: .constant(nil)) { _ in }
}
