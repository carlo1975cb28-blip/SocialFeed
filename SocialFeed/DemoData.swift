//
//  DemoData.swift
//  SocialFeed
//
//  Sample accounts and photos so the app looks alive before you connect
//  a real Instagram account. Images come from picsum.photos (public
//  placeholder image service).
//

import Foundation

enum DemoData {

    static let accounts: [InstagramAccount] = [
        InstagramAccount(id: "demo-mom", username: "mom_adventures",
                         accountType: "PERSONAL", mediaCount: 12,
                         accessToken: "demo", tokenExpiry: nil, lastSynced: Date()),
        InstagramAccount(id: "demo-bro", username: "leo.travels",
                         accountType: "PERSONAL", mediaCount: 9,
                         accessToken: "demo", tokenExpiry: nil, lastSynced: Date()),
        InstagramAccount(id: "demo-me", username: "me",
                         accountType: "CREATOR", mediaCount: 15,
                         accessToken: "demo", tokenExpiry: nil, lastSynced: Date())
    ]

    static func media() -> [MediaItem] {
        var items: [MediaItem] = []
        let captions = [
            "Sunday hike 🌄", "Best pasta in town 🍝", "Golden hour",
            "Family picnic", "New puppy!", "Beach day 🏖️",
            "Birthday cake 🎂", "Roadtrip vibes", "Morning coffee ☕️",
            "Garden is blooming 🌷", nil, "Weekend market"
        ]
        var seed = 10
        for account in accounts {
            let count = Int.random(in: 8...14)
            for _ in 0..<count {
                seed += 1
                let url = URL(string: "https://picsum.photos/seed/\(seed)/600/600")
                items.append(
                    MediaItem(
                        id: "demo-\(seed)",
                        accountID: account.id,
                        ownerUsername: account.username,
                        kind: .image,
                        imageURL: url,
                        mediaURL: url,
                        permalink: URL(string: "https://instagram.com"),
                        caption: captions.randomElement() ?? nil,
                        timestamp: Date().addingTimeInterval(-Double(seed) * 43_200)
                    )
                )
            }
        }
        return items.shuffled()
    }
}
