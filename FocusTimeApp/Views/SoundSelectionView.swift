import SwiftUI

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

struct SoundSelectionView: View {
    let groups: [SoundGroup]
    @Binding var selectedSound: Sound?
    var onSelect: (Sound) -> Void

    var body: some View {
        ZStack {
            Color(red: 21/255, green: 21/255, blue: 21/255).ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 24) {
                    Color.clear
                        .frame(width: 20, height: 20)
                    ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                        VStack(spacing: 24) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(group.title)
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                WrappingHStack(spacing: 8, lineSpacing: 8) {
                                    ForEach(group.sounds) { sound in
                                        SoundButton(sound: sound,
                                                    isSelected: sound == selectedSound) {
                                            selectedSound = sound
                                            onSelect(sound)
                                        }
                                    }
                                }
                            }
                            RoundedRectangle(cornerRadius: 1)
                                .fill(Color.white.opacity(0.1))
                                .frame(height: 1)
                        }
                    }
                    Link(destination: URL(string: "https://buymeacoffee.com/lenkevich")!) {
                        HStack(spacing: 4) {
                            Text("Support the developer")
                            Image(systemName: "arrow.up.forward")
                        }
                        .font(.system(size: 16, weight: .regular))
                        .underline(true, color: .white.opacity(0.7))
                        .foregroundStyle(.white)
                        .opacity(0.7)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }.padding(.horizontal, 20)
            }
        }
    }
}

#Preview {
    SoundSelectionView(groups: appSoundGroups, selectedSound: .constant(nil)) { _ in }
}
