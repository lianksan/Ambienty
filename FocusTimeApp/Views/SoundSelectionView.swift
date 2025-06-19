import SwiftUI

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: sound.icon)
                    .font(.system(size: 24))
                    .frame(width: 36, height: 36)
                Text(sound.name)
                    .font(.system(size: 20, weight: .semibold))
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 20)
            .padding(.vertical, 19)
            .background(background)
            .cornerRadius(24)
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.white.opacity(isSelected ? 0 : 0.08), lineWidth: 1)
            )
        }
    }

    private var background: Color {
        if isSelected {
            return .white
        } else {
            return .clear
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
                VStack(spacing: 24) {
                    Color.clear
                        .frame(width: 12, height: 02)
                    ForEach(groups) { group in
                        VStack(spacing: 12) {
                            Text(group.title)
                                .padding(.horizontal, 22)
                                .font(.system(size: 28, weight: .bold))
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
