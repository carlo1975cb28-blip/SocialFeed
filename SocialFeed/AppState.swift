//
//  AppState.swift
//  SocialFeed
//
//  The single source of truth for the app: configuration, connected
//  accounts, the aggregated feed, and the actions to load / refresh it.
//

import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {

    // MARK: - Published UI state

    @Published var accounts: [InstagramAccount] = []
    @Published var media: [MediaItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    /// When on, the app shows sample data instead of hitting the network.
    @Published var demoMode: Bool {
        didSet {
            UserDefaults.standard.set(demoMode, forKey: Keys.demoMode)
            Task { await reload() }
        }
    }

    // MARK: - Configuration

    @Published var appID: String {
        didSet { UserDefaults.standard.set(appID, forKey: Keys.appID) }
    }
    @Published var redirectURI: String {
        didSet { UserDefaults.standard.set(redirectURI, forKey: Keys.redirectURI) }
    }
    /// Stored in the Keychain rather than UserDefaults.
    @Published var appSecret: String {
        didSet { Keychain.set(appSecret, for: Keys.appSecret) }
    }

    var config: InstagramConfig {
        InstagramConfig(appID: appID, appSecret: appSecret, redirectURI: redirectURI)
    }

    var api: InstagramAPI { InstagramAPI(config: config) }

    // MARK: - Keys

    private enum Keys {
        static let appID = "ig.appID"
        static let redirectURI = "ig.redirectURI"
        static let appSecret = "ig.appSecret"
        static let accounts = "ig.accounts.json"
        static let demoMode = "ig.demoMode"
    }

    // MARK: - Init

    init() {
        let defaults = UserDefaults.standard
        appID = defaults.string(forKey: Keys.appID) ?? ""
        redirectURI = defaults.string(forKey: Keys.redirectURI) ?? InstagramConfig.defaultRedirect
        appSecret = Keychain.get(Keys.appSecret) ?? ""

        // If the user has never connected anything, default to demo mode so
        // there is something to look at on first launch.
        let stored = loadAccounts()
        accounts = stored
        if defaults.object(forKey: Keys.demoMode) == nil {
            demoMode = stored.isEmpty
        } else {
            demoMode = defaults.bool(forKey: Keys.demoMode)
        }
    }

    // MARK: - Account persistence

    private func loadAccounts() -> [InstagramAccount] {
        guard let json = Keychain.get(Keys.accounts),
              let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([InstagramAccount].self, from: data) else {
            return []
        }
        return decoded
    }

    private func persistAccounts() {
        guard let data = try? JSONEncoder().encode(accounts),
              let json = String(data: data, encoding: .utf8) else { return }
        Keychain.set(json, for: Keys.accounts)
    }

    // MARK: - Add / remove accounts

    /// Called by the login flow once we have an authorization code.
    func completeLogin(with code: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let (shortToken, _) = try await api.exchangeCodeForToken(code)
            let (longToken, expiry) = try await api.exchangeForLongLivedToken(shortToken)
            let profile = try await api.fetchProfile(token: longToken)

            var account = InstagramAccount(
                id: profile.id,
                username: profile.username ?? "instagram_user",
                accountType: profile.accountType,
                mediaCount: profile.mediaCount,
                accessToken: longToken,
                tokenExpiry: expiry,
                lastSynced: nil
            )

            // Replace if this account was already connected.
            if let index = accounts.firstIndex(where: { $0.id == account.id }) {
                account.lastSynced = accounts[index].lastSynced
                accounts[index] = account
            } else {
                accounts.append(account)
            }
            persistAccounts()
            await reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeAccount(_ account: InstagramAccount) {
        accounts.removeAll { $0.id == account.id }
        media.removeAll { $0.accountID == account.id }
        persistAccounts()
    }

    // MARK: - Loading media

    func reload() async {
        if demoMode {
            accounts = accounts.isEmpty ? DemoData.accounts : accounts
            media = DemoData.media()
            return
        }
        await refreshAll()
    }

    func refreshAll() async {
        guard !demoMode else { await reload(); return }
        guard !accounts.isEmpty else { media = []; return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        var aggregated: [MediaItem] = []
        var problems: [String] = []

        for var account in accounts {
            do {
                try await refreshTokenIfNeeded(&account)
                let items = try await api.fetchMedia(for: account)
                aggregated.append(contentsOf: items)

                account.lastSynced = Date()
                if let index = accounts.firstIndex(where: { $0.id == account.id }) {
                    accounts[index] = account
                }
            } catch {
                problems.append("@\(account.username): \(error.localizedDescription)")
            }
        }

        persistAccounts()
        media = aggregated.sorted {
            ($0.timestamp ?? .distantPast) > ($1.timestamp ?? .distantPast)
        }
        if !problems.isEmpty {
            errorMessage = problems.joined(separator: "\n")
        }
    }

    /// Refreshes the long-lived token if it expires within a week.
    private func refreshTokenIfNeeded(_ account: inout InstagramAccount) async throws {
        guard let expiry = account.tokenExpiry else { return }
        let weekFromNow = Date().addingTimeInterval(7 * 24 * 3600)
        guard expiry < weekFromNow else { return }

        let (newToken, newExpiry) = try await api.refreshToken(account.accessToken)
        account.accessToken = newToken
        account.tokenExpiry = newExpiry
    }

    // MARK: - Filtering helpers

    func media(for accountID: String?) -> [MediaItem] {
        guard let accountID else { return media }
        return media.filter { $0.accountID == accountID }
    }
}
