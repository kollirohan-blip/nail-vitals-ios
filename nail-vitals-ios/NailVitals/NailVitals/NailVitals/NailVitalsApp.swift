//
//  NailVitalsApp.swift
//  NailVitals
//
//  Created by Sowjanya Kolli on 8/14/26.
//

import SwiftUI

/// true = open the Detection Lab test screen instead of the normal app.
let showDetectionLab = false

/// true = show the hand-pose numbers under the capture button (testing only).
let showDebugReadout = false

/// true = take the photo by itself once the finger has held aligned for
/// a moment (the shutter button still works).
let autoCaptureEnabled = true

/// true = glowing live outline of the finger while framing (turn off if the
/// phone gets hot during a long demo; the corner brackets remain).
let liveOutlineEnabled = true

@main
struct NailVitalsApp: App {
    @State private var showSplash = true
    @State private var splashFading = false
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .automatic

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showDetectionLab {
                    DetectionLabView()
                } else {
                    ContentView(splashFinished: !showSplash || splashFading)
                }
                if showSplash {
                    SplashView(onFading: { splashFading = true }) { showSplash = false }
                        .zIndex(1)
                }
            }
            // Automatic, White or Dark, picked on Home. The camera stays dark.
            .preferredColorScheme(appearance.colorScheme)
            // Off-white on dark, black on light, unless a view says otherwise.
            .foregroundStyle(Theme.text)
        }
    }
}
