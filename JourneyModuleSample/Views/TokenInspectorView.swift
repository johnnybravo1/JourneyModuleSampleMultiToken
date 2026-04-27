//
//  TokenInspectorView.swift
//  JourneyModuleSample
//
//  Created by john noble on 22/04/2026.
//


import SwiftUI
import PingOidc
import PingStorage

struct TokenInspectorView: View {
    @State private var standardToken: String = "Not Found"
    @State private var stepUpToken: String = "Not Found"

    var body: some View {
        List {
            Section(header: Text("Standard Storage")) {
                Text(standardToken)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.blue)
            }
            
            Section(header: Text("Step-Up Storage")) {
                Text(stepUpToken)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.green)
            }
            
            Button("Refresh Tokens") {
                loadTokens()
            }
        }
        .navigationTitle("Token Storage")
        .onAppear(perform: loadTokens)
    }

    private func loadTokens() {
        // Wrap in a Task to support async calls from a sync button/onAppear
        Task {
            let stdStorage = KeychainStorage<Token>(account: "standard_session_tokens")
            let stepStorage = KeychainStorage<Token>(account: "stepup_session_tokens")
            
            // Added 'await' to both calls
            let std = try? await stdStorage.get()
            let step = try? await stepStorage.get()
            
            // Update UI on the Main Actor
            await MainActor.run {
                standardToken = std?.accessToken ?? "No Token Found"
                stepUpToken = step?.accessToken ?? "No Token Found"
            }
        }
    }

}
