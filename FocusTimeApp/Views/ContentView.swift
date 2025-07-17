//
//  ContentView.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI
import AVKit
import WrappingHStack

struct ContentView: View {

    @StateObject private var soundPlayer = SoundPlayer(sounds: allSounds)
    @State private var isThemesListPresented = false
    @State private var diceRotation = 0.0
    @StateObject private var timer = CountdownTimer()

    var body: some View {
        VStack {
            ZStack {
                if let sound = soundPlayer.currentSound {
                    BackgroundView(fileName: sound.background, isPaused: Binding(get: { soundPlayer.isPaused }, set: { _ in }))
                        .id(sound.background)
                        .ignoresSafeArea()
                        .clipShape(RoundedCorners(radius: 30, corners: [.bottomLeft, .bottomRight]))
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
                            
                            HStack(spacing: 8) {
                                Button(action: {
                                    if soundPlayer.isPaused {
                                        soundPlayer.resume()
                                    } else {
                                        soundPlayer.pause()
                                    }
                                }) {
                                    Image(systemName: "pause.fill")
                                }
                                .buttonStyle(PrimaryButtonStyle(horPadding: 0, isOn: soundPlayer.isPaused))
                                
                                Button(action: {
                                    isThemesListPresented = true
                                }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "music.note.list")
                                        Text("Sounds")
                                    }
                                }
                                .sheet(isPresented: $isThemesListPresented) {
                                    SoundSelectionView(groups: appSoundGroups,
                                                       selectedSound: Binding(
                                                        get: { soundPlayer.currentSound },
                                                        set: { if let s = $0 {
                                                            if soundPlayer.isPaused {
                                                                soundPlayer.resume()
                                                            }
                                                            soundPlayer.play(sound: s)
                                                        }})) {
                                                            newSound in
                                                            if soundPlayer.isPaused {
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
                                    if soundPlayer.isPaused {
                                        soundPlayer.resume()
                                    }
                                    soundPlayer.playRandom()
                                }) {
                                    Image(systemName: "die.face.5.fill")
                                        .rotationEffect(.degrees(diceRotation))
                                }
                                .buttonStyle(PrimaryButtonStyle(horPadding: 0, isOn: false))
                            }
                        }
                        .padding(.bottom, 32)
                    }
                }
            }
            timerSection
        }
        .task {
            soundPlayer.playRandom()
        }
        .onAppear {
            timer.onFinish = {
                if !soundPlayer.isPaused {
                    soundPlayer.pause()
                }
            }
        }
        .background(Color(red: 21/255, green: 21/255, blue: 21/255).ignoresSafeArea())
    }

    private var timerSection: some View {
        VStack {
            if let remaining = timer.remaining {
                HStack(spacing: 12) {
                    Text(remaining.timerString)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Button("+30m") {
                        timer.add(seconds: 1800)
                    }
                    .buttonStyle(PrimaryButtonStyle(horPadding: 20, isOn: false))
                    Button(action: { timer.cancel() }) {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(PrimaryButtonStyle(horPadding: 0, isOn: false))
                }
                .padding(.vertical, 16)
            } else {
                let options: [(String, Int)] = [
                    ("5m", 5 * 60),
                    ("15m", 15 * 60),
                    ("30m", 30 * 60),
                    ("1h", 60 * 60),
                    ("1.5h", 90 * 60),
                    ("3h", 180 * 60),
                    ("6h", 360 * 60)
                ]
                WrappingHStack(alignment: .center) {
                    ForEach(options, id: \.1) { option in
                        Button(option.0) {
                            timer.start(seconds: option.1)
                        }
                        .buttonStyle(PrimaryButtonStyle(horPadding: 20, isOn: false))
                    }
                }
                .padding(.vertical, 16)
            }
        }
    }
}

// MARK: - Button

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


// MARK: - Background

struct BackgroundView: View {
    let fileName: String
    @Binding var isPaused: Bool

    var body: some View {
        Group {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        }
        .saturation(isPaused ? 0.5 : 1)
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

struct RoundedCorners: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(roundedRect: rect,
                                byRoundingCorners: corners,
                                cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
    }
}

#Preview {
    ContentView()
}
