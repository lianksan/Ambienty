//
//  FocusTimeAppApp.swift
//  FocusTimeApp
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI

@main
struct FocusTimeAppApp: App {
    init() {
        // Alerts take their prominent button's fill from UIKit's tint, not SwiftUI's
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = .white
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .fontDesign(.rounded)
                // The app is dark only
                .preferredColorScheme(.dark)
        }
    }
}
