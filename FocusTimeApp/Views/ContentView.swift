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

    @StateObject private var resourceManager: OnDemandResourceManager
    @StateObject private var soundPlayer: SoundPlayer
    @State private var isThemesListPresented = false
    @State private var diceRotation = 0.0
    @StateObject private var timer = CountdownTimer()

    init() {
        let manager = OnDemandResourceManager(sounds: allSounds)
        _resourceManager = StateObject(wrappedValue: manager)
        _soundPlayer = StateObject(wrappedValue: SoundPlayer(sounds: allSounds, resourceManager: manager))
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if let sound = soundPlayer.currentSound {
                    BackgroundView(fileName: sound.background, isPaused: Binding(get: { soundPlayer.isPaused }, set: { _ in }))
                        .id(sound.background)
                        .frame(width: UIScreen.main.bounds.width)
                        .clipShape(RoundedCorners(radius: 40, corners: [.bottomLeft, .bottomRight]))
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
                                        Text("All Sounds")
                                    }
                                }
                                .sheet(isPresented: $isThemesListPresented) {
                                    SoundSelectionView(
                                        groups: appSoundGroups,
                                        selectedSound: Binding(
                                            get: { soundPlayer.currentSound },
                                            set: { if let s = $0 {
                                                if soundPlayer.isPaused {
                                                    soundPlayer.resume()
                                                }
                                                soundPlayer.play(sound: s)
                                            }}
                                        ),
                                        onSelect: { newSound in
                                            if soundPlayer.isPaused {
                                                soundPlayer.resume()
                                            }
                                            soundPlayer.play(sound: newSound)
                                        },
                                        onRemove: { removedSound in
                                            if soundPlayer.currentSound == removedSound {
                                                soundPlayer.playRandom()
                                            }
                                        }
                                    )
                                    .presentationDetents([.large])
                                    .presentationDragIndicator(.visible)
                                    .environmentObject(resourceManager)
                                    .environmentObject(soundPlayer)
                                }
                                .buttonStyle(PrimaryButtonStyle(horPadding: 24, isOn: false))
                                
//                                Button(action: {
//                                    withAnimation(.easeInOut(duration: 0.6)) {
//                                        diceRotation += 360
//                                    }
//                                    if soundPlayer.isPaused {
//                                        soundPlayer.resume()
//                                    }
//                                    soundPlayer.playRandom()
//                                }) {
//                                    Image(systemName: "die.face.5.fill")
//                                        .rotationEffect(.degrees(diceRotation))
//                                }
//                                .buttonStyle(PrimaryButtonStyle(horPadding: 0, isOn: false))
                            }
                        }
                        .padding(.bottom, 44)
                    }
                }
            }
            timerSection
                .padding(.top, 28)
                .padding(.bottom, 8)
                .padding(.horizontal, 20)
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
                VStack(spacing: 12) {
                    Text("The sound will be paused in")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(.white.opacity(0.6))
                    Rectangle()
                        .frame(height: 1)
                        .foregroundColor(.white.opacity(0.08))
                    HStack(spacing: 6) {
                        Text(remaining.timerString)
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(.white.opacity(0.8))
                            .monospacedDigit()
                            .padding(.trailing, 6)
                            .animation(nil, value: remaining)
                        Button("+30m") {
                            timer.add(seconds: 1800)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        Button(action: { timer.cancel() }) {
                            Image(systemName: "xmark")
                        }
                        .buttonStyle(SecondaryButtonStyle(
                            foregroundColor: Color.red.opacity(0.9),
                            backgroundColor: Color.red.opacity(0.1),
                            isCircleType: true
                        ))
                    }
                }
            } else {
                VStack(spacing: 12) {
                    Text("Automatically pause after:")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(.white.opacity(0.6))
                    Rectangle()
                        .frame(height: 1)
                        .foregroundColor(.white.opacity(0.08))
                    let options: [(String, Int)] = [
                        ("5m", 5 * 60),
                        ("15m", 15 * 60),
                        ("30m", 30 * 60),
                        ("1h", 60 * 60),
                        ("1.5h", 90 * 60),
                        ("3h", 180 * 60),
                        ("6h", 360 * 60)
                    ]
                    WrappingHStack(alignment: .center, horizontalSpacing: 6, verticalSpacing: 6) {
                        ForEach(options, id: \.1) { option in
                            Button(option.0) {
                                timer.start(seconds: option.1)
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Buttons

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

struct SecondaryButtonStyle: ButtonStyle {
    var foregroundColor: Color = Color.white.opacity(0.9)
    var backgroundColor: Color = Color.white.opacity(0.05)
    var isCircleType: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(foregroundColor)
            .frame(height: 48)
            .frame(width: isCircleType ? 48 : nil)
            .padding(.horizontal, isCircleType ? 0 : 20)
            .background(backgroundColor, in: RoundedRectangle(cornerRadius: 40, style: .continuous))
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
