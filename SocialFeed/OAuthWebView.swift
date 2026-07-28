//
//  OAuthWebView.swift
//  SocialFeed
//
//  A WKWebView-backed login window. It loads Instagram's authorize page,
//  watches for navigation to your configured redirect URI, and pulls the
//  `code` (or `error`) out of that URL — without ever loading the redirect.
//

import SwiftUI
import WebKit

// MARK: - The SwiftUI sheet shown when adding an account

struct LoginSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    /// Called with the authorization code on success.
    var onCode: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Connect an Instagram account")
                    .font(.headline)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(12)

            Divider()

            if let url = state.api.authorizationURL(), state.config.isConfigured {
                OAuthWebView(
                    authURL: url,
                    redirectURI: state.redirectURI,
                    onResult: handleResult
                )
            } else {
                notConfiguredView
            }
        }
        .frame(width: 520, height: 640)
    }

    private var notConfiguredView: some View {
        VStack(spacing: 12) {
            Image(systemName: "gearshape.2")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("Add your Instagram App ID and Secret in Settings first.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func handleResult(_ result: Result<String, InstagramError>) {
        switch result {
        case .success(let code):
            dismiss()
            onCode(code)
        case .failure(let error):
            state.errorMessage = error.localizedDescription
            dismiss()
        }
    }
}

// MARK: - NSViewRepresentable wrapper around WKWebView

struct OAuthWebView: NSViewRepresentable {
    let authURL: URL
    let redirectURI: String
    let onResult: (Result<String, InstagramError>) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(redirectURI: redirectURI, onResult: onResult)
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Use a fresh, non-persistent data store so each login starts clean
        // and multiple family members can log in one after another.
        config.websiteDataStore = .nonPersistent()

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.load(URLRequest(url: authURL))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    // MARK: Coordinator

    final class Coordinator: NSObject, WKNavigationDelegate {
        let redirectURI: String
        let onResult: (Result<String, InstagramError>) -> Void
        private var finished = false

        init(redirectURI: String, onResult: @escaping (Result<String, InstagramError>) -> Void) {
            self.redirectURI = redirectURI
            self.onResult = onResult
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {

            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            // Is this navigation heading to our redirect URI?
            if url.absoluteString.hasPrefix(redirectURI), !finished {
                finished = true
                decisionHandler(.cancel)
                handleRedirect(url)
                return
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            reportFailureIfNeeded(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            // A failed load of the redirect host (e.g. localhost) is expected
            // if the redirect slips past — the code was already captured.
            reportFailureIfNeeded(error)
        }

        private func reportFailureIfNeeded(_ error: Error) {
            guard !finished else { return }
            let nsError = error as NSError
            // Ignore "frame load interrupted" which happens when we cancel.
            if nsError.code == 102 || nsError.code == NSURLErrorCancelled { return }
        }

        private func handleRedirect(_ url: URL) {
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let query = comps?.queryItems ?? []

            if let code = query.first(where: { $0.name == "code" })?.value {
                // Instagram sometimes appends "#_" to the code.
                let cleaned = code.replacingOccurrences(of: "#_", with: "")
                onResult(.success(cleaned))
                return
            }

            let errorReason = query.first(where: { $0.name == "error_description" })?.value
                ?? query.first(where: { $0.name == "error" })?.value
                ?? "The login was cancelled or denied."
            onResult(.failure(.authFailed(errorReason)))
        }
    }
}
