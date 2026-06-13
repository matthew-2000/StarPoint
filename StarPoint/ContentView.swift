//
//  ContentView.swift
//  StarPoint
//
//  Created by Matteo Ercolino on 13/06/2026.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("StarPoint")
                    .font(.largeTitle.weight(.bold))

                Text("Apple Watch is the main match experience.")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    Label("Match setup", systemImage: "person.2")
                    Label("Scoring preferences", systemImage: "slider.horizontal.3")
                    Label("Match history", systemImage: "clock.arrow.circlepath")
                }
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)

                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .navigationTitle("StarPoint")
        }
    }
}

#Preview {
    ContentView()
}
