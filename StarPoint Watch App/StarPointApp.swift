//
//  StarPointApp.swift
//  StarPoint Watch App
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

@main
struct StarPoint_Watch_AppApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // SwiftUI date formats read the environment locale; keep it on the copy language.
                .environment(\.locale, L10n.locale)
        }
    }
}
