//
//  ContentView.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI
import AVFoundation

struct SoundToggleButton: View {
    let fileName: String
    let displayName: String

    @State private var player: AVAudioPlayer?
    @State private var isPlaying: Bool = false

    var body: some View {
        Button(action: toggle) {
            HStack {
                Text(displayName.capitalized)
                Image(systemName: isPlaying ? "pause.circle" : "play.circle")
            }
        }
        .onAppear(perform: prepare)
    }

    private func prepare() {
        if player == nil {
            if let url = Bundle.main.url(forResource: fileName, withExtension: "mp3") {
                do {
                    player = try AVAudioPlayer(contentsOf: url)
                    player?.numberOfLoops = -1
                    player?.prepareToPlay()
                } catch {
                    print("Failed to initialize player for \(fileName): \(error)")
                }
            }
        }
    }

    private func toggle() {
        guard let player = player else { return }
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
    }
}

struct ContentView: View {
    var body: some View {
        VStack(spacing: 20) {
            SoundToggleButton(fileName: "forest", displayName: "Forest")
            SoundToggleButton(fileName: "rain", displayName: "Rain")
            SoundToggleButton(fileName: "sea", displayName: "Sea")
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
