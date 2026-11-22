//
//  AmbientyApp.swift
//  Ambienty
//
//  Created by Павел Ленкевич on 15.06.25.
//

import SwiftUI

@main
struct AmbientyApp: App {
    /// One model for every window and for the menu bar
    @ObservedObject private var model = AppModel.shared

    init() {
        #if os(iOS)
        // Alerts take their prominent button's fill from UIKit's tint, not SwiftUI's
        UIView.appearance(whenContainedInInstancesOf: [UIAlertController.self]).tintColor = .white
        // Navigation bars are drawn by UIKit and don't follow SwiftUI's font design
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: UIFont.rounded(.headline)]
        bar.largeTitleTextAttributes = [.font: UIFont.rounded(.largeTitle, weight: .bold)]
        let buttons = UIBarButtonItem.appearance()
        for state in [UIControl.State.normal, .highlighted, .disabled] {
            buttons.setTitleTextAttributes([.font: UIFont.rounded(.body)], for: state)
        }
        #endif
    }

    var body: some Scene {
        #if os(iOS)
        WindowGroup {
            // SF Pro Rounded and Apple's text styles throughout
            ContentView(model: model)
                .fontDesign(.rounded)
                // The app is dark only
                .preferredColorScheme(.dark)
        }
        #else
        // One window, brought back from the menu bar; closing it leaves the sound playing
        Window("Ambienty", id: MacWindow.main) {
            MacContentView(model: model)
                .fontDesign(.rounded)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)

        // While the timer runs the bar shows its countdown in place of the icon
        MenuBarExtra {
            MenuBarControls(model: model)
                .fontDesign(.rounded)
                .preferredColorScheme(.dark)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
        #endif
    }
}

#if os(iOS)
extension UIFont {
    /// SF Pro Rounded at a text style's size, so it still follows Dynamic Type.
    static func rounded(_ style: UIFont.TextStyle, weight: UIFont.Weight? = nil) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style)
        let weighted = weight.map { UIFont.systemFont(ofSize: base.pointSize, weight: $0) }
            ?? UIFont.systemFont(ofSize: base.pointSize,
                                 weight: style == .headline ? .semibold : .regular)
        guard let descriptor = weighted.fontDescriptor.withDesign(.rounded) else { return weighted }
        return UIFont(descriptor: descriptor, size: base.pointSize)
    }
}
#endif
