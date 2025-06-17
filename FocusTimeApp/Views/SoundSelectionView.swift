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
                Text(sound.name)
                    .font(.system(size: 20, weight: .semibold))
            }
            .foregroundStyle(foreground)
            .padding(.vertical, 24)
            .padding(.horizontal, 16)
            .frame(minWidth: 0)
            .background(background)
            .cornerRadius(24)
        }
        .buttonStyle(.plain)
    }

    private var background: Color {
        if isSelected {
            return .white
        } else {
            return Color(red: 34/255, green: 34/255, blue: 34/255)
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
        ScrollView {
            VStack(spacing: 24) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 16) {
                        Text(group.title)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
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
                    .padding(.horizontal, 20)
                }
            }
            .padding(.vertical, 20)
        }
        .background(Color(red: 24/255, green: 24/255, blue: 24/255).ignoresSafeArea())
    }
}

#Preview {
    SoundSelectionView(groups: appSoundGroups, selectedSound: .constant(nil)) { _ in }
}
