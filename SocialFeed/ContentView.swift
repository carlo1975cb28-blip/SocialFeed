//
//  ContentView.swift
//  SocialFeed
//
//  The main window: a sidebar listing connected accounts and a detail
//  pane showing the aggregated photo grid.
//

import SwiftUI

/// Sidebar selection.
enum FeedSelection: Hashable {
    case all
    case account(String)
}

struct ContentView: View {
    @EnvironmentObject private var state: AppState

    @State private var selection: FeedSelection? = .all
    @State private var showingLogin = false
    @State private var showingSettings = false

    var body: some View {
        NavigationSplitView {
            sidebar
                .frame(minWidth: 220)
        } detail: {
            FeedView(selection: selection ?? .all)
                .toolbar { toolbarContent }
        }
        .sheet(isPresented: $showingLogin) {
            LoginSheet { code in
                Task { await state.completeLogin(with: code) }
            }
            .environmentObject(state)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView(isSheet: true)
                .environmentObject(state)
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $selection) {
            Section("Feed") {
                Label("All Photos", systemImage: "square.grid.2x2")
                    .tag(FeedSelection.all)
            }

            Section("Accounts") {
                if state.accounts.isEmpty {
                    Text("No accounts connected")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                ForEach(state.accounts) { account in
                    accountRow(account)
                        .tag(FeedSelection.account(account.id))
                        .contextMenu {
                            Button(role: .destructive) {
                                state.removeAccount(account)
                                if selection == .account(account.id) { selection = .all }
                            } label: {
                                Label("Remove Account", systemImage: "trash")
                            }
                        }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) { sidebarFooter }
    }

    private func accountRow(_ account: InstagramAccount) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color(hue: Double(account.colorSeed) / 360.0,
                            saturation: 0.5, brightness: 0.9))
                .frame(width: 26, height: 26)
                .overlay(
                    Text(String(account.username.prefix(1)).uppercased())
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                )
            VStack(alignment: .leading, spacing: 1) {
                Text("@\(account.username)")
                    .lineLimit(1)
                if let count = account.mediaCount {
                    Text("\(count) posts")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var sidebarFooter: some View {
        VStack(spacing: 8) {
            Toggle(isOn: $state.demoMode) {
                Label("Demo mode", systemImage: "sparkles")
                    .font(.callout)
            }
            .toggleStyle(.switch)
            .controlSize(.small)

            Button {
                showingLogin = true
            } label: {
                Label("Connect Instagram", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.demoMode)

            Button {
                showingSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(10)
        .background(.bar)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            if state.demoMode {
                Label("Demo Mode", systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                Task { await state.refreshAll() }
            } label: {
                if state.isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .disabled(state.isLoading)
            .help("Refresh feed")
        }
    }
}
