# SocialFeed

A native **macOS** app (SwiftUI) that connects one or more **Instagram** accounts and shows their photos in a single, unified grid. Built for personal use — a nice way to keep up with your friends' and family's photos in one window.

<p align="center">Instagram-only · Multi-account · Keychain-backed tokens · Demo mode</p>

---

## What it does

- 🔐 **Connect Instagram accounts** via the official OAuth login (Instagram API with Instagram Login).
- 👨‍👩‍👧‍👦 **Multiple accounts** — each family member logs in once; their photos are merged into one feed.
- 🖼️ **Photo grid** with a full-size detail view, video/album badges, and captions.
- 🔄 **Refresh** on demand (⌘R) with automatic long-lived-token refresh.
- ✨ **Demo mode** — the app is fully browsable with sample photos before you connect anything.
- 🔒 Tokens and your app secret are stored in the **macOS Keychain**, never in plain files.

---

## ⚠️ Important: how Instagram access actually works

This is a platform rule from Meta, not a limitation of this app:

> The Instagram API **only returns photos for accounts that have authorized this app.** There is **no** way to browse arbitrary people's feeds or the accounts you follow.

So the model for "friends and family" is:

1. Each person is added as a **tester** on your Meta app (one-time, free).
2. Each person **logs in once** inside SocialFeed (they can do it on your Mac).
3. From then on, their latest photos show up in your grid and refresh automatically.

While your Meta app stays in **Development Mode**, you can add up to ~25 tester accounts and read their media **without going through Meta's App Review**. You only need App Review if you want to distribute this publicly — which you don't for personal use.

Accounts must be **Instagram Business or Creator** accounts (switching is free and instant in the Instagram app: *Settings → Account type and tools*).

---

## Requirements

- macOS 13 (Ventura) or later
- Xcode 16 or later
- A free [Meta for Developers](https://developers.facebook.com) account

---

## Part 1 — One-time Meta app setup (~15–30 min)

You only do this once.

1. **Create a developer account** at [developers.facebook.com](https://developers.facebook.com) and verify it (phone/payment — no charge).
2. **Create an app**: *My Apps → Create App*. Choose a use case that offers Instagram access (e.g. *"Other" → "Business"*), name it (e.g. `SocialFeed`).
3. In the app dashboard, add the **Instagram** product → open **API setup with Instagram login**.
4. Note your **Instagram App ID** and **Instagram App Secret** (this is the *Instagram* app ID under the Instagram product — not the top-level Facebook App ID).
5. Under **Business login settings**, add a **Valid OAuth Redirect URI**. Use exactly:
   ```
   https://localhost/socialfeed/auth
   ```
   You don't have to host anything there — the app intercepts the redirect internally and reads the login result before that page ever loads.
6. Add your testers: **App roles → Roles** (or the Instagram testers section) → invite the Instagram usernames of the people whose photos you want to see. Each person accepts the invite from within their Instagram app (*Settings → Apps and websites → Tester invites*).

> 💡 Your own account is available immediately as the app owner/admin — you can test end-to-end with just yourself first.

---

## Part 2 — Build & run the app

1. Open **`SocialFeed.xcodeproj`** in Xcode.
2. If prompted about signing, pick *Sign to Run Locally* (or select your personal team). The app uses no sandbox entitlements, so local runs work without a paid Apple Developer account.
3. Press **⌘R** to build and run.

On first launch the app opens in **Demo mode** so you can see the layout with sample photos.

---

## Part 3 — Connect your real accounts

1. In the app, open **Settings** (the button in the sidebar footer, or ⌘,).
2. Paste your **Instagram App ID** and **Instagram App Secret**.
3. Make sure the **Redirect URI** matches what you configured in the dashboard (default is already filled in).
4. Turn **off** *Demo mode* in the sidebar.
5. Click **Connect Instagram**, log in as yourself (or have a family member log in), and approve access.
6. Repeat **Connect Instagram** for each additional account. All their photos merge into **All Photos**, and you can filter by account in the sidebar.

Press ⌘R (or the refresh button) any time to pull the latest posts.

---

## Project structure

```
SocialFeed.xcodeproj
SocialFeed/
├─ SocialFeedApp.swift     App entry point + Settings scene
├─ ContentView.swift       Sidebar (accounts) + detail layout
├─ FeedView.swift          Photo grid, cells, and full-size detail
├─ SettingsView.swift      Credentials form
├─ OAuthWebView.swift      WKWebView login + redirect interception
├─ InstagramAPI.swift      OAuth token exchange, refresh, media fetch
├─ AppState.swift          App state, persistence, feed aggregation
├─ Keychain.swift          Secure storage for tokens & secret
├─ Models.swift            Data models + API response types
└─ DemoData.swift          Sample data for Demo mode
```

---

## Troubleshooting

| Problem | Fix |
| --- | --- |
| "Invalid platform app" / redirect error | The **Redirect URI** in Settings must match the dashboard **exactly** (trailing slash included). |
| Login window shows an error page | Confirm the account is a **Business/Creator** account and is an accepted **tester** on your app. |
| "Credentials incomplete" in Settings | Make sure you used the **Instagram** App ID/Secret (under the Instagram product), not the Facebook App ID. |
| Photos don't refresh | Tokens last ~60 days and auto-refresh; use ⌘R to force a refresh. Re-connect the account if a token was revoked. |
| Nothing loads but no error | Toggle **Demo mode** off — real fetching only runs when it's off. |

---

## Notes & limitations

- **Instagram only.** (Twitter/X was intentionally left out — its API now requires a paid plan to read posts.)
- Only the **authorized accounts'** own media is available — this is an Instagram platform restriction.
- This is a personal-use tool; it is not affiliated with or endorsed by Meta/Instagram.
