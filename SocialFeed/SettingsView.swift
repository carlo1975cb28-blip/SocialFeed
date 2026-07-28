//
//  SettingsView.swift
//  SocialFeed
//
//  Where you paste the credentials from your Meta App Dashboard. Used both
//  as the standard macOS Settings window (Cmd+,) and as a sheet from the
//  sidebar.
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    var isSheet: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            if isSheet {
                HStack {
                    Text("Settings").font(.headline)
                    Spacer()
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
                .padding(12)
                Divider()
            }

            Form {
                Section {
                    TextField("Instagram App ID", text: $state.appID)
                        .textFieldStyle(.roundedBorder)
                    SecureField("Instagram App Secret", text: $state.appSecret)
                        .textFieldStyle(.roundedBorder)
                    TextField("Redirect URI", text: $state.redirectURI)
                        .textFieldStyle(.roundedBorder)
                } header: {
                    Text("Meta App Credentials")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Find these in the Meta App Dashboard under Instagram → API setup with Instagram login.")
                        Text("The Redirect URI must exactly match a “Valid OAuth Redirect URI” you add in the dashboard. You don't need to host anything there — the app captures the login result before that page loads.")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Section {
                    HStack {
                        statusDot(state.config.isConfigured)
                        Text(state.config.isConfigured
                             ? "Credentials look complete."
                             : "Credentials incomplete.")
                        Spacer()
                    }
                    Button("Reset Redirect URI to default") {
                        state.redirectURI = InstagramConfig.defaultRedirect
                    }
                } header: {
                    Text("Status")
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: isSheet ? 520 : 480, height: isSheet ? 460 : 420)
    }

    private func statusDot(_ ok: Bool) -> some View {
        Circle()
            .fill(ok ? Color.green : Color.orange)
            .frame(width: 10, height: 10)
    }
}
