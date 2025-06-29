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
    @State private var isPaused = false

    var body: some View {
        ZStack {
            if let sound = soundPlayer.currentSound {
                BackgroundView(fileName: sound.background, isPaused: $isPaused)
                    .id(sound.background)
                    .ignoresSafeArea()
            }
            
            VStack {
                Spacer()
                if let sound = soundPlayer.currentSound {
                    VStack(spacing: 24) {
                        
                        VStack(spacing: 4) {
                            if let icon = sound.icon {
                                Image(systemName: icon)
                            } else if let color = sound.circleColor {
                                Circle()
                                    .stroke(color.opacity(0.3), lineWidth: 16)
                                    .fill(color)
                                    .frame(width: 28, height: 28)
                                    .padding(.bottom, 6)
                            }
                            Text(sound.name)
                        }
                        .font(.system(size: 40))
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        
                        HStack(spacing: 10) {
                            Button(action: {
                                isPaused.toggle()
                                if isPaused {
                                    soundPlayer.pause()
                                    ButtonFeedback.shared.play(.unmute)
                                } else {
                                    soundPlayer.resume()
                                    ButtonFeedback.shared.play(.mute)
                                }
                                ButtonFeedback.shared.vibrate()
                            }) {
                                Image(systemName: "pause.fill")
                            }
                            .buttonStyle(PrimaryButtonStyle(horPadding: 0, isOn: isPaused))

                            Button(action: {
                                isThemesListPresented = true
                                ButtonFeedback.shared.play(.popup)
                                ButtonFeedback.shared.vibrate()
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "music.note.list")
                                    Text("All Sounds")
                                }
                            }
                            .sheet(isPresented: $isThemesListPresented) {
                                SoundSelectionView(groups: appSoundGroups,
                                                   selectedSound: Binding(
                                                    get: { soundPlayer.currentSound },
                                                    set: { if let s = $0 {
                                                        if isPaused {
                                                            isPaused = false
                                                            soundPlayer.resume()
                                                        }
                                                        soundPlayer.play(sound: s)
                                                    }})) {
                                                        newSound in
                                                            if isPaused {
                                                                isPaused = false
                                                                soundPlayer.resume()
                                                            }
                                                            soundPlayer.play(sound: newSound)
                                                    }
                                                    .presentationDetents([.large])
                                                    .presentationDragIndicator(.visible)
                            }
                            .buttonStyle(PrimaryButtonStyle(horPadding: 24, isOn: false))

                            Button(action: {
                                withAnimation(.easeInOut(duration: 0.6)) {
                                    diceRotation += 360
                                }
                                if isPaused {
                                    isPaused = false
                                    soundPlayer.resume()
                                }
                                soundPlayer.playRandom()
                                ButtonFeedback.shared.play(.click)
                                ButtonFeedback.shared.vibrate()
                            }) {
                                Image(systemName: "die.face.5.fill")
                                    .rotationEffect(.degrees(diceRotation))
                            }
                            .buttonStyle(PrimaryButtonStyle(horPadding: 0, isOn: false))
                        }
//                        HStack {
//                            Text("Support the developer")
//                                .font(.system(size: 16))
//                                .fontWeight(.light)
//                                .foregroundStyle(.white)
//                            Image(systemName: "arrow.right")
//                        }
                    }
                    .padding(.bottom, 32)
                }
            }
        }
        .task {
            soundPlayer.playRandom()
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    let horPadding: Int
    var isOn: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(isOn ? .black : .white)
            .frame(minWidth: 52, minHeight: 52)
            .padding(.horizontal, CGFloat(horPadding))
            .background(isOn ? Color.orange : Color.clear)
            .background(isOn ? .ultraThickMaterial : .ultraThinMaterial, in: RoundedRectangle(cornerRadius: 40, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 40, style: .continuous)
                    .stroke(Color.white.opacity(0.3), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(isOn ? 0 : 0.1), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}


// BACKGROUND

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
        .saturation(isPaused ? 0.5 : 1)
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
                    if !isPaused {
                        queue.play()
                    }
                }
            }
            .onChange(of: isPaused) {
                if isPaused {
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

#Preview {
    ContentView()
}
