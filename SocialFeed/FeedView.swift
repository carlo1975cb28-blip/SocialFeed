//
//  FeedView.swift
//  SocialFeed
//
//  The photo grid and the full-size detail view.
//

import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var state: AppState
    let selection: FeedSelection

    @State private var detailItem: MediaItem?

    private let columns = [GridItem(.adaptive(minimum: 160, maximum: 220), spacing: 4)]

    private var items: [MediaItem] {
        switch selection {
        case .all: return state.media
        case .account(let id): return state.media(for: id)
        }
    }

    var body: some View {
        Group {
            if let error = state.errorMessage, items.isEmpty {
                errorState(error)
            } else if items.isEmpty && !state.isLoading {
                emptyState
            } else {
                grid
            }
        }
        .navigationTitle(title)
        .sheet(item: $detailItem) { item in
            MediaDetailView(item: item)
        }
    }

    private var title: String {
        switch selection {
        case .all: return "All Photos"
        case .account(let id):
            return state.accounts.first(where: { $0.id == id }).map { "@\($0.username)" } ?? "Photos"
        }
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(items) { item in
                    MediaCell(item: item)
                        .onTapGesture { detailItem = item }
                }
            }
            .padding(4)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 52))
                .foregroundStyle(.secondary)
            Text("No photos yet")
                .font(.title3.weight(.semibold))
            Text(state.demoMode
                 ? "Turn off Demo mode and connect an account to see real photos."
                 : "Connect an Instagram account to start seeing photos here.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48))
                .foregroundStyle(.orange)
            Text("Something went wrong")
                .font(.title3.weight(.semibold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
            Button("Try Again") {
                Task { await state.refreshAll() }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}

// MARK: - Grid cell

struct MediaCell: View {
    let item: MediaItem

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AsyncImage(url: item.imageURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                case .failure:
                    placeholder(systemImage: "photo")
                case .empty:
                    ZStack {
                        Rectangle().fill(.quaternary)
                        ProgressView().controlSize(.small)
                    }
                @unknown default:
                    placeholder(systemImage: "photo")
                }
            }
            .frame(minHeight: 160)
            .aspectRatio(1, contentMode: .fill)
            .clipped()

            if item.kind == .video {
                badge(systemImage: "play.fill")
            } else if item.kind == .album {
                badge(systemImage: "square.on.square")
            }
        }
        .contentShape(Rectangle())
        .cornerRadius(6)
        .help(item.caption ?? "@\(item.ownerUsername)")
    }

    private func badge(systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.caption)
            .foregroundStyle(.white)
            .padding(5)
            .background(.black.opacity(0.55), in: Circle())
            .padding(6)
    }

    private func placeholder(systemImage: String) -> some View {
        ZStack {
            Rectangle().fill(.quaternary)
            Image(systemName: systemImage)
                .font(.title)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Detail view

struct MediaDetailView: View {
    let item: MediaItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("@\(item.ownerUsername)", systemImage: "person.crop.circle")
                    .font(.headline)
                Spacer()
                if let permalink = item.permalink {
                    Link(destination: permalink) {
                        Label("Open in Instagram", systemImage: "arrow.up.right.square")
                    }
                }
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(12)

            Divider()

            AsyncImage(url: item.imageURL) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                case .failure:
                    Image(systemName: "photo").font(.largeTitle).foregroundStyle(.secondary)
                case .empty:
                    ProgressView()
                @unknown default:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black.opacity(0.03))

            if let caption = item.caption, !caption.isEmpty {
                Divider()
                ScrollView {
                    Text(caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 120)
            }

            if let date = item.timestamp {
                Text(date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
            }
        }
        .frame(width: 720, height: 720)
    }
}
