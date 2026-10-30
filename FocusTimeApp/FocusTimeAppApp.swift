//
//  FocusTimeAppApp.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI

@main
struct FocusTimeAppApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .fontDesign(.rounded)
                // The app is dark only
                .preferredColorScheme(.dark)
        }
    }
}
