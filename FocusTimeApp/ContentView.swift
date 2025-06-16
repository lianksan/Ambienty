//
//  ContentView.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI

struct ContentView: View {
    private let groups = [
        SoundGroup(title: "Natural", sounds: [
            Sound(name: "Forest", icon: "tree"),
            Sound(name: "Rain", icon: "cloud.rain"),
            Sound(name: "Sea", icon: "drop"),
            Sound(name: "Fire", icon: "flame"),
            Sound(name: "Waterfall", icon: "water.waves")
        ])
    ]

    var body: some View {

        SoundSelectionView(groups: groups)
      
        ZStack {
            Image("fire")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()

            VStack {
                Spacer()

                VStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.white)

                    Text("Bonfire")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)

                    Button("All themes") {
                        // action placeholder
                    }
                    .buttonStyle(LiquidGlassButtonStyle())
                }
                .padding(.bottom, 30)
            }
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
