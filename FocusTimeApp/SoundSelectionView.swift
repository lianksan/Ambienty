import SwiftUI

struct Sound: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let icon: String
}

struct SoundGroup: Identifiable {
    let id = UUID()
    let title: String
    let sounds: [Sound]
}

struct SoundButton: View {
    let sound: Sound
    let isSelected: Bool
    var action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: sound.icon)
                Text(sound.name)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background)
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }

    private var background: some View {
        Group {
            if isSelected {
                Color.accentColor.opacity(0.3)
            } else if hovering {
                Color.gray.opacity(0.2)
            } else {
                Color.clear
            }
        }
    }
}

struct SoundSelectionView: View {
    let groups: [SoundGroup]
    @State private var selectedSound: Sound?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.title)
                        .font(.headline)
                    ForEach(group.sounds) { sound in
                        SoundButton(sound: sound,
                                    isSelected: sound == selectedSound) {
                            selectedSound = sound
                        }
                    }
                }
            }
        }
        .padding()
    }
}

#Preview {
    SoundSelectionView(groups: [
        SoundGroup(title: "Natural", sounds: [
            Sound(name: "Forest", icon: "tree"),
            Sound(name: "Rain", icon: "cloud.rain"),
            Sound(name: "Sea", icon: "drop"),
            Sound(name: "Fire", icon: "flame"),
            Sound(name: "Waterfall", icon: "water.waves")
        ])
    ])
}
