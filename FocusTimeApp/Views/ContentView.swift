//
//  ContentView.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI
import AVKit
import UIKit

struct ContentView: View {

    @StateObject private var soundPlayer = SoundPlayer(sounds: allSounds)
    @State private var isThemesListPresented = false
    @State private var diceRotation = 0.0

    var body: some View {
        ZStack {
            if let sound = soundPlayer.currentSound {
                BackgroundView(fileName: sound.background, isPaused: $soundPlayer.isPaused)
                    .id(sound.background)
                    .ignoresSafeArea()
            }
            
            VStack {
                Spacer()

                if let sound = soundPlayer.currentSound {
                    VStack(spacing: 24) {
                        VStack(spacing: 4) {
                            Image(systemName: sound.icon)
                                .font(.system(size: 36))
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                            
                            Text(sound.name)
                                .font(.system(size: 48))
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                        }
                        HStack(spacing: 8) {
                            Button(action: {
                                soundPlayer.togglePause()
                            }) {
                                Image(systemName: "pause.fill")
                                    .font(.system(size: 24, weight: .bold))
                            }
                            .buttonStyle(soundPlayer.isPaused ? ActiveCircleButtonStyle() : CircleGlassButtonStyle())

                            Button(action: {
                                isThemesListPresented = true
                            }) {
                                Label("All Sounds", systemImage: "music.note.list")
                            }
                            .sheet(isPresented: $isThemesListPresented) {
                                SoundSelectionView(groups: appSoundGroups,
                                                   selectedSound: Binding(
                                                    get: { soundPlayer.currentSound },
                                                    set: { if let s = $0 { soundPlayer.play(sound: s) } })) { newSound in
                                        soundPlayer.play(sound: newSound)
                                }
                                .presentationDetents([.large])
                                .presentationDragIndicator(.visible)
                            }
                            .buttonStyle(LiquidGlassButtonStyle())

                            Button(action: {
                                withAnimation(.easeInOut(duration: 0.6)) {
                                    diceRotation += 360
                                }
                                soundPlayer.playRandom()
                            }) {
                                Image(systemName: "die.face.5.fill")
                                    .font(.system(size: 24, weight: .bold))
                                    .rotationEffect(.degrees(diceRotation))
                            }
                            .buttonStyle(CircleGlassButtonStyle())
                        }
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

struct BackgroundView: View {
    let fileName: String
    @Binding var isPaused: Bool

    var body: some View {
        Group {
            if let url = videoURL {
                LoopingVideoPlayer(url: url, isPaused: $isPaused)
                    .id(url)
            } else if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
    }

    private var videoURL: URL? {
        guard fileName.lowercased().hasSuffix(".mp4") else { return nil }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let url = Bundle.main.url(forResource: base, withExtension: ext, subdirectory: "Backgrounds") {
            return url
        }
        if let url = Bundle.main.url(forResource: base, withExtension: ext) {
            return url
        }
        return Bundle.main.url(forResource: "Backgrounds/" + base, withExtension: ext)
    }

    private var image: UIImage? {
        guard !fileName.lowercased().hasSuffix(".mp4") else { return nil }
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        if let path = Bundle.main.path(forResource: base, ofType: ext, inDirectory: "Backgrounds") {
            return UIImage(contentsOfFile: path)
        }
        if let path = Bundle.main.path(forResource: base, ofType: ext) {
            return UIImage(contentsOfFile: path)
        }
        if let path = Bundle.main.path(forResource: "Backgrounds/" + base, ofType: ext) {
            return UIImage(contentsOfFile: path)
        }
        if let image = UIImage(named: fileName) { return image }
        return nil
    }
}

struct LoopingVideoPlayer: View {
    let url: URL
    @Binding var isPaused: Bool
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                if player == nil {
                    let item = AVPlayerItem(url: url)
                    let queue = AVQueuePlayer(playerItem: item)
                    looper = AVPlayerLooper(player: queue, templateItem: item)
                    player = queue
                    if isPaused {
                        queue.pause()
                    } else {
                        queue.play()
                    }
                }
            }
            .onChange(of: isPaused) { paused in
                if paused {
                    player?.pause()
                } else {
                    player?.play()
                }
            }
            .onDisappear {
                player?.pause()
                player = nil
                looper = nil
            }
            .disabled(true)
            .scaledToFill()
    }
}

struct LiquidGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 20))
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 40, style: .continuous)
                    .stroke(Color.white.opacity(0.5), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct CircleGlassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(
                Circle()
                    .stroke(Color.white.opacity(0.5), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct ActiveCircleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.black)
            .frame(width: 56, height: 56)
            .background(Color.orange, in: Circle())
            .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

#Preview {
    ContentView()
}
