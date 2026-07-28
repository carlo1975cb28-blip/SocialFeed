//
//  InstagramAPI.swift
//  SocialFeed
//
//  Networking layer for the "Instagram API with Instagram Login" (Business
//  Login) flow. Handles the OAuth code exchange, long-lived token exchange,
//  token refresh, profile lookup, and paged media fetching.
//
//  Docs: https://developers.facebook.com/docs/instagram-platform
//

import Foundation

/// Holds the credentials you create in the Meta App Dashboard.
struct InstagramConfig {
    /// The *Instagram App ID* (Instagram product → API setup), not the
    /// top-level Facebook App ID.
    var appID: String
    var appSecret: String
    /// Must exactly match a "Valid OAuth Redirect URI" in the dashboard.
    /// We never actually load it — we intercept it inside the login window.
    var redirectURI: String

    var isConfigured: Bool {
        !appID.trimmingCharacters(in: .whitespaces).isEmpty &&
        !appSecret.trimmingCharacters(in: .whitespaces).isEmpty &&
        !redirectURI.trimmingCharacters(in: .whitespaces).isEmpty
    }

    static let defaultRedirect = "https://localhost/socialfeed/auth"
}

struct InstagramAPI {
    let config: InstagramConfig

    private let graphHost = "https://graph.instagram.com"
    private let authHost = "https://www.instagram.com"
    private let tokenHost = "https://api.instagram.com"

    /// Permissions required to read a professional account's own media.
    private let scopes = "instagram_business_basic"

    // MARK: - Step 1: build the URL we load in the login window

    func authorizationURL() -> URL? {
        var comps = URLComponents(string: "\(authHost)/oauth/authorize")
        comps?.queryItems = [
            URLQueryItem(name: "client_id", value: config.appID),
            URLQueryItem(name: "redirect_uri", value: config.redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scopes)
        ]
        return comps?.url
    }

    // MARK: - Step 2: exchange the returned code for a short-lived token

    /// Returns (shortLivedToken, userID).
    func exchangeCodeForToken(_ code: String) async throws -> (String, String) {
        guard let url = URL(string: "\(tokenHost)/oauth/access_token") else {
            throw InstagramError.invalidResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let form = [
            "client_id": config.appID,
            "client_secret": config.appSecret,
            "grant_type": "authorization_code",
            "redirect_uri": config.redirectURI,
            "code": code
        ]
        request.httpBody = Self.formEncode(form).data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.throwIfError(data: data, response: response)

        // Response may be a flat object or wrapped in a "data" array.
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw InstagramError.invalidResponse
        }

        func extract(from dict: [String: Any]) -> (String, String)? {
            guard let token = dict["access_token"] as? String else { return nil }
            let userID: String
            if let idString = dict["user_id"] as? String { userID = idString }
            else if let idNum = dict["user_id"] as? NSNumber { userID = idNum.stringValue }
            else { userID = "" }
            return (token, userID)
        }

        if let result = extract(from: json) {
            return result
        }
        if let array = json["data"] as? [[String: Any]],
           let first = array.first,
           let result = extract(from: first) {
            return result
        }
        throw InstagramError.authFailed("Missing access token in response.")
    }

    // MARK: - Step 3: upgrade the short-lived token to a long-lived one (~60 days)

    /// Returns (longLivedToken, expiryDate).
    func exchangeForLongLivedToken(_ shortToken: String) async throws -> (String, Date) {
        var comps = URLComponents(string: "\(graphHost)/access_token")
        comps?.queryItems = [
            URLQueryItem(name: "grant_type", value: "ig_exchange_token"),
            URLQueryItem(name: "client_secret", value: config.appSecret),
            URLQueryItem(name: "access_token", value: shortToken)
        ]
        guard let url = comps?.url else { throw InstagramError.invalidResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        try Self.throwIfError(data: data, response: response)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["access_token"] as? String else {
            throw InstagramError.invalidResponse
        }
        let seconds = (json["expires_in"] as? NSNumber)?.doubleValue ?? (60 * 24 * 3600)
        return (token, Date().addingTimeInterval(seconds))
    }

    // MARK: - Refresh a long-lived token before it expires

    func refreshToken(_ token: String) async throws -> (String, Date) {
        var comps = URLComponents(string: "\(graphHost)/refresh_access_token")
        comps?.queryItems = [
            URLQueryItem(name: "grant_type", value: "ig_refresh_token"),
            URLQueryItem(name: "access_token", value: token)
        ]
        guard let url = comps?.url else { throw InstagramError.invalidResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        try Self.throwIfError(data: data, response: response)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let newToken = json["access_token"] as? String else {
            throw InstagramError.invalidResponse
        }
        let seconds = (json["expires_in"] as? NSNumber)?.doubleValue ?? (60 * 24 * 3600)
        return (newToken, Date().addingTimeInterval(seconds))
    }

    // MARK: - Profile

    func fetchProfile(token: String) async throws -> IGProfileResponse {
        var comps = URLComponents(string: "\(graphHost)/me")
        comps?.queryItems = [
            URLQueryItem(name: "fields", value: "id,username,account_type,media_count"),
            URLQueryItem(name: "access_token", value: token)
        ]
        guard let url = comps?.url else { throw InstagramError.invalidResponse }

        let (data, response) = try await URLSession.shared.data(from: url)
        try Self.throwIfError(data: data, response: response)
        return try JSONDecoder().decode(IGProfileResponse.self, from: data)
    }

    // MARK: - Media (with pagination)

    /// Fetches up to `maxPages` pages of media for the given account.
    func fetchMedia(for account: InstagramAccount, maxPages: Int = 3) async throws -> [MediaItem] {
        let fields = "id,caption,media_type,media_url,thumbnail_url,permalink,timestamp,username,children{media_url,media_type,thumbnail_url}"
        var comps = URLComponents(string: "\(graphHost)/me/media")
        comps?.queryItems = [
            URLQueryItem(name: "fields", value: fields),
            URLQueryItem(name: "limit", value: "25"),
            URLQueryItem(name: "access_token", value: account.accessToken)
        ]

        var nextURL = comps?.url
        var pagesFetched = 0
        var items: [MediaItem] = []

        while let url = nextURL, pagesFetched < maxPages {
            let (data, response) = try await URLSession.shared.data(from: url)
            try Self.throwIfError(data: data, response: response)

            let page = try JSONDecoder().decode(IGMediaResponse.self, from: data)
            items.append(contentsOf: page.data.map { Self.mapNode($0, account: account) })

            pagesFetched += 1
            if let next = page.paging?.next {
                nextURL = URL(string: next)
            } else {
                nextURL = nil
            }
        }
        return items
    }

    // MARK: - Helpers

    private static func mapNode(_ node: IGMediaNode, account: InstagramAccount) -> MediaItem {
        let kind = MediaKind(apiType: node.mediaType)

        // Choose the best still image to show.
        let imageString: String?
        switch kind {
        case .video:
            imageString = node.thumbnailURL ?? node.mediaURL
        case .album:
            let firstChild = node.children?.data.first
            imageString = firstChild?.mediaURL ?? firstChild?.thumbnailURL ?? node.mediaURL
        default:
            imageString = node.mediaURL ?? node.thumbnailURL
        }

        let formatter = ISO8601DateFormatter()
        // Instagram timestamps look like 2024-05-01T12:00:00+0000.
        formatter.formatOptions = [.withInternetDateTime]

        return MediaItem(
            id: node.id,
            accountID: account.id,
            ownerUsername: node.username ?? account.username,
            kind: kind,
            imageURL: imageString.flatMap(URL.init(string:)),
            mediaURL: node.mediaURL.flatMap(URL.init(string:)),
            permalink: node.permalink.flatMap(URL.init(string:)),
            caption: node.caption,
            timestamp: node.timestamp.flatMap { formatter.date(from: $0) }
        )
    }

    private static func formEncode(_ params: [String: String]) -> String {
        params.map { key, value in
            let v = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
            return "\(key)=\(v)"
        }.joined(separator: "&")
    }

    /// Inspects the response for an Instagram error payload and throws a
    /// readable message if present.
    private static func throwIfError(data: Data, response: URLResponse) throws {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let error = json["error"] as? [String: Any],
               let message = error["message"] as? String {
                throw InstagramError.api(message)
            }
            if let errorType = json["error_type"] as? String,
               let message = json["error_message"] as? String {
                throw InstagramError.api("\(errorType): \(message)")
            }
        }
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw InstagramError.api("HTTP \(http.statusCode). \(body)")
        }
    }
}
