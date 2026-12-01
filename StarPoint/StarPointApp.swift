//
//  StarPointApp.swift
//  StarPoint
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

@main
struct StarPointApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // SwiftUI date formats read the environment locale; keep it on the copy language.
                .environment(\.locale, L10n.locale)
        }
    }
}
