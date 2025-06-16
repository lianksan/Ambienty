//
//  ContentView.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI

struct ContentView: View {

    @StateObject private var soundPlayer = SoundPlayer(sounds: allSounds)
    @State private var isThemesListPresented = false

    var body: some View {
        ZStack {
            if let sound = soundPlayer.currentSound {
                Image(sound.background)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            }

            VStack {
                Spacer()

                if let sound = soundPlayer.currentSound {
                    VStack(spacing: 8) {
                        Image(systemName: sound.icon + ".fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.white)

                        Text(sound.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white)

                        Button("All themes") {
                            isThemesListPresented = true
                        }
                        .sheet(isPresented: $isThemesListPresented) {
                            SoundSelectionView(groups: appSoundGroups,
                                               selectedSound: Binding(
                                                get: { soundPlayer.currentSound },
                                                set: { if let s = $0 { soundPlayer.play(sound: s) } })) { newSound in
                                soundPlayer.play(sound: newSound)
                            }
                            .presentationDetents([.medium, .large])
                            .presentationDragIndicator(.visible)
                        }
                        .buttonStyle(LiquidGlassButtonStyle())
                    }
                    .padding(.bottom, 30)
                }
            }
        }
        .task {
            soundPlayer.playRandom()
        }
    }
}

struct LiquidGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 32)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.8), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

#Preview {
    ContentView()
}
