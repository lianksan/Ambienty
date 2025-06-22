import SwiftUI

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                if let icon = sound.icon {
                    Image(systemName: icon)
                        .font(.system(size: 24))
                        .frame(width: 36, height: 36)
                } else if let color = sound.circleColor {
                    Circle()
                        .fill(color)
                        .frame(width: 24, height: 24)
                        .frame(width: 36, height: 36)
                }
                Text(sound.name)
                    .font(.system(size: 20, weight: .semibold))
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(isSelected ? Color.white : Color.clear)
            .cornerRadius(20)
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(isSelected ? 0 : 0.08), lineWidth: 1)
            )
        }
    }

    private var foreground: Color {
        if isSelected {
            return Color(red: 24/255, green: 24/255, blue: 24/255)
        } else {
            return .white
        }
    }
}

struct SoundSelectionView: View {
    let groups: [SoundGroup]
    @Binding var selectedSound: Sound?
    var onSelect: (Sound) -> Void

    var body: some View {
        ZStack {
            Color(red: 24/255, green: 24/255, blue: 24/255).ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 20) {
                    Color.clear
                        .frame(width: 20, height: 20)
                    ForEach(groups) { group in
                        VStack(spacing: 8) {
                            Text(group.title)
                                .padding(.horizontal, 22)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white)
                                .opacity(0.5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    Color.clear
                                        .frame(width: 12, height: 12)
                                    ForEach(group.sounds) { sound in
                                        SoundButton(sound: sound,
                                                    isSelected: sound == selectedSound) {
                                            selectedSound = sound
                                            onSelect(sound)
                                        }
                                    }
                                    Color.clear
                                        .frame(width: 12, height: 12)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                    Spacer()
                }
            }
        }
    }
}

#Preview {
    SoundSelectionView(groups: appSoundGroups, selectedSound: .constant(nil)) { _ in }
}
