import SwiftUI

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: sound.icon)
                    .font(.system(size: 24))
                    .frame(width: 36, height: 36)
                Text(sound.name)
                    .font(.system(size: 20, weight: .semibold))
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
            .background(background)
            .cornerRadius(24)
        }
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
        ZStack {
            Color(red: 24/255, green: 24/255, blue: 24/255).ignoresSafeArea()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 32) {
                    ForEach(groups) { group in
                        VStack(spacing: 16) {
                            Text(group.title)
                                .padding(.horizontal, 24)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.white)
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
