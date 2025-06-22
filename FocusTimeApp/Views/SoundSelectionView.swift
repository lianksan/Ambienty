import SwiftUI

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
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
                    ForEach(groups) { group in
                        VStack(spacing: 8) {
                            Text(group.title)
                                .padding(.horizontal, 22)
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
