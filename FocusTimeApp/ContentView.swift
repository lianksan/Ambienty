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
    }
}

#Preview {
    ContentView()
}
