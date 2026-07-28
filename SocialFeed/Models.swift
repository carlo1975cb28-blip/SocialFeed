//
//  Models.swift
//  SocialFeed
//
//  Core data models for accounts and media, plus the Codable structures
//  used to decode Instagram Graph API responses.
//

import Foundation

// MARK: - Connected account

/// A single Instagram account that has authorized the app.
/// Each friend / family member becomes one of these once they log in.
struct InstagramAccount: Identifiable, Codable, Hashable {
    /// The Instagram user id returned by the API.
    let id: String
    var username: String
    var accountType: String?
    var mediaCount: Int?

    /// Long-lived access token (valid ~60 days, refreshable).
    var accessToken: String
    /// When the long-lived token expires.
    var tokenExpiry: Date?
    /// When we last refreshed media for this account.
    var lastSynced: Date?

    /// A stable color seed used to tint the account's avatar placeholder.
    var colorSeed: Int { abs(id.hashValue) % 360 }

    static func == (lhs: InstagramAccount, rhs: InstagramAccount) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - A displayable media item

enum MediaKind: String, Codable {
    case image
    case video
    case album
    case unknown

    init(apiType: String?) {
        switch apiType?.uppercased() {
        case "IMAGE": self = .image
        case "VIDEO": self = .video
        case "CAROUSEL_ALBUM": self = .album
        default: self = .unknown
        }
    }
}

/// A flattened media item ready to show in the grid.
struct MediaItem: Identifiable, Hashable {
    let id: String
    /// Which connected account this belongs to.
    let accountID: String
    let ownerUsername: String
    let kind: MediaKind
    /// Best still image to display (photo, or a video's thumbnail).
    let imageURL: URL?
    /// The underlying media url (video url for videos, image url for images).
    let mediaURL: URL?
    let permalink: URL?
    let caption: String?
    let timestamp: Date?
}

// MARK: - Instagram Graph API response models

struct IGProfileResponse: Decodable {
    let id: String
    let username: String?
    let accountType: String?
    let mediaCount: Int?

    enum CodingKeys: String, CodingKey {
        case id, username
        case accountType = "account_type"
        case mediaCount = "media_count"
    }
}

struct IGMediaResponse: Decodable {
    let data: [IGMediaNode]
    let paging: IGPaging?
}

struct IGPaging: Decodable {
    let next: String?
}

struct IGMediaNode: Decodable {
    let id: String
    let caption: String?
    let mediaType: String?
    let mediaURL: String?
    let thumbnailURL: String?
    let permalink: String?
    let timestamp: String?
    let username: String?
    let children: IGChildren?

    enum CodingKeys: String, CodingKey {
        case id, caption, permalink, timestamp, username, children
        case mediaType = "media_type"
        case mediaURL = "media_url"
        case thumbnailURL = "thumbnail_url"
    }
}

struct IGChildren: Decodable {
    let data: [IGChildNode]
}

struct IGChildNode: Decodable {
    let id: String
    let mediaType: String?
    let mediaURL: String?
    let thumbnailURL: String?

    enum CodingKeys: String, CodingKey {
        case id
        case mediaType = "media_type"
        case mediaURL = "media_url"
        case thumbnailURL = "thumbnail_url"
    }
}

// MARK: - API error

enum InstagramError: LocalizedError {
    case notConfigured
    case invalidResponse
    case api(String)
    case authFailed(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Instagram App ID / Secret are not set. Open Settings and add them."
        case .invalidResponse:
            return "The server returned an unexpected response."
        case .api(let message):
            return message
        case .authFailed(let message):
            return "Login failed: \(message)"
        }
    }
}
