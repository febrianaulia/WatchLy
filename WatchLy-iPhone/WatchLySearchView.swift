import SwiftUI

private enum SearchMediaFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case movies = "Movies"
    case series = "Series"
    var id: String { rawValue }
}

enum WatchLyCategoryPick {
    case indonesian
    case anime
    case genre(MediaGenre)
}

struct WatchLySearchView: View {
    @ObservedObject var tmdb: TMDBService
    let trending: [MediaItem]
    let movieGenres: [MediaGenre]
    let onSelectItem: (MediaItem) -> Void
    let onPlayItem: (MediaItem) -> Void
    let onPickCategory: (WatchLyCategoryPick) -> Void
    let onDismiss: () -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var filter: SearchMediaFilter = .all
    @State private var results: [MediaItem] = []
    @State private var searching = false
    @State private var error: String?
    @State private var contentVisible = false
    @FocusState private var isSearchFocused: Bool

    private var isCompact: Bool { sizeClass == .compact }
    private var hPad: CGFloat { isCompact ? 16 : 36 }

    private var filteredResults: [MediaItem] {
        switch filter {
        case .all: return results
        case .movies: return results.filter { !$0.isTV }
        case .series: return results.filter { $0.isTV }
        }
    }

    private let moodCards: [(name: String, icon: String, colors: [Color], pick: String?, genreName: String?)] = [
        ("Indonesian", "sparkles", [Color(red: 0.72, green: 0.11, blue: 0.16), Color(red: 0.30, green: 0.05, blue: 0.09)], "indonesian", nil),
        ("Anime", "star.fill", [Color(red: 0.82, green: 0.24, blue: 0.56), Color(red: 0.34, green: 0.09, blue: 0.28)], "anime", nil),
        ("Action", "flame.fill", [Color(red: 0.85, green: 0.30, blue: 0.10), Color(red: 0.34, green: 0.08, blue: 0.05)], nil, "Action"),
        ("Sci-Fi", "wand.and.stars", [Color(red: 0.22, green: 0.42, blue: 0.88), Color(red: 0.11, green: 0.12, blue: 0.38)], nil, "Science Fiction"),
        ("Horror", "moon.stars.fill", [Color(red: 0.32, green: 0.10, blue: 0.44), Color(red: 0.10, green: 0.05, blue: 0.16)], nil, "Horror"),
        ("Comedy", "face.smiling.fill", [Color(red: 0.16, green: 0.58, blue: 0.46), Color(red: 0.06, green: 0.22, blue: 0.20)], nil, "Comedy"),
        ("Drama", "theatermasks.fill", [Color(red: 0.62, green: 0.38, blue: 0.14), Color(red: 0.24, green: 0.14, blue: 0.07)], nil, "Drama"),
        ("Thriller", "bolt.fill", [Color(red: 0.26, green: 0.34, blue: 0.44), Color(red: 0.09, green: 0.12, blue: 0.18)], nil, "Thriller")
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Top Liquid Glass Search Header (matches iPad/iPhone floating chrome seamlessly)
            WatchLyGlassGroup(spacing: isCompact ? 10 : 12) {
                HStack(spacing: isCompact ? 10 : 12) {
                    Button { closeSmoothly() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: isCompact ? 16 : 17, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: isCompact ? 40 : 44, height: isCompact ? 40 : 44)
                            .watchLyLiquidGlass(.controlClear, in: Circle())
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .accessibilityLabel("Back")

                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: isCompact ? 15 : 16, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.70))

                        TextField(
                            isCompact ? "Search movies, series..." : "Search movies, series, anime, Indonesian...",
                            text: $query
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: isCompact ? 15 : 16, weight: .medium))
                        .foregroundStyle(.white)
                        .focused($isSearchFocused)
                        .submitLabel(.search)

                        if !query.isEmpty {
                            Button {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    query = ""
                                    results = []
                                    error = nil
                                }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, isCompact ? 14 : 18)
                    .frame(height: isCompact ? 42 : 46)
                    .watchLyLiquidGlass(.frostedRegular, in: Capsule())

                    if !isCompact {
                        Button("Cancel") { closeSmoothly() }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.84))
                            .buttonStyle(.plain)
                            .padding(.leading, 4)
                    }
                }
            }
            .padding(.horizontal, hPad)
            .padding(.top, isCompact ? 10 : 16)
            .padding(.bottom, isCompact ? 12 : 16)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: isCompact ? 24 : 30) {
                    if query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                        discoverBeforeTyping
                    } else if searching {
                        HStack(spacing: 12) {
                            ProgressView().tint(.white)
                            Text("Searching WatchLy catalog...")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(WatchLyTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 80)
                    } else if let error {
                        VStack(spacing: 12) {
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 32))
                                .foregroundStyle(WatchLyTheme.netflixRed)
                            Text(error)
                                .font(.system(size: 15))
                                .foregroundStyle(WatchLyTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 80)
                    } else if filteredResults.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "film.stack")
                                .font(.system(size: 36))
                                .foregroundStyle(.white.opacity(0.32))
                            Text("No titles found for “\(query)”")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.white)
                            Text("Try searching with another title, keyword, or filter.")
                                .font(.system(size: 13.5))
                                .foregroundStyle(WatchLyTheme.textMuted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 80)
                        .padding(.horizontal, 24)
                    } else {
                        searchResultsContent
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 60)
                .opacity(contentVisible ? 1 : 0)
                .offset(y: contentVisible ? 0 : 10)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(WatchLyTheme.canvas.ignoresSafeArea())
        .onAppear {
            withAnimation(.snappy(duration: 0.28, extraBounce: 0.04)) {
                contentVisible = true
            }
            // Wait until the opening transition finishes cleanly before bringing up keyboard (prevents mid-flight stutter!)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
                isSearchFocused = true
            }
        }
        .onChange(of: query) { _, value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 2 else {
                results = []
                error = nil
                return
            }
            Task {
                try? await Task.sleep(for: .milliseconds(320))
                if value == query {
                    await performSearch(trimmed)
                }
            }
        }
    }

    private func closeSmoothly() {
        isSearchFocused = false
        onDismiss()
    }

    // MARK: - Before Typing: Quick Genres + Top Searches

    private var discoverBeforeTyping: some View {
        let categoryColumns: [GridItem] = isCompact
            ? Array(repeating: GridItem(.flexible(), spacing: 10), count: 2)
            : [GridItem(.adaptive(minimum: 180, maximum: 260), spacing: 14)]

        let topSearchColumns: [GridItem] = isCompact
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 340, maximum: 560), spacing: 14)]

        return VStack(alignment: .leading, spacing: isCompact ? 26 : 32) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Browse Categories")
                    .font(.system(size: isCompact ? 18 : 20, weight: .bold, design: .default))
                    .tracking(-0.3)
                    .foregroundStyle(.white)
                    .padding(.horizontal, hPad)

                LazyVGrid(columns: categoryColumns, spacing: isCompact ? 10 : 14) {
                    ForEach(moodCards, id: \.name) { card in
                        Button {
                            isSearchFocused = false
                            if card.pick == "indonesian" {
                                onPickCategory(.indonesian)
                            } else if card.pick == "anime" {
                                onPickCategory(.anime)
                            } else if let targetName = card.genreName,
                                      let matched = movieGenres.first(where: { $0.name.localizedCaseInsensitiveContains(targetName) }) {
                                onPickCategory(.genre(matched))
                            } else {
                                query = card.name
                            }
                        } label: {
                            HStack(spacing: isCompact ? 8 : 12) {
                                Image(systemName: card.icon)
                                    .font(.system(size: isCompact ? 15 : 18, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.92))
                                Text(card.name)
                                    .font(.system(size: isCompact ? 14 : 15.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.65))
                            }
                            .padding(.horizontal, isCompact ? 14 : 18)
                            .frame(height: isCompact ? 52 : 62)
                            .background(
                                LinearGradient(colors: card.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(.white.opacity(0.14), lineWidth: 1)
                            )
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                    }
                }
                .padding(.horizontal, hPad)
            }

            if !trending.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Top Searches")
                        .font(.system(size: isCompact ? 18 : 20, weight: .bold, design: .default))
                        .tracking(-0.3)
                        .foregroundStyle(.white)
                        .padding(.horizontal, hPad)

                    LazyVGrid(columns: topSearchColumns, spacing: isCompact ? 10 : 12) {
                        ForEach(trending.prefix(10)) { item in
                            HStack(spacing: isCompact ? 12 : 14) {
                                Button {
                                    isSearchFocused = false
                                    onSelectItem(item)
                                } label: {
                                    HStack(spacing: isCompact ? 12 : 14) {
                                        CachedImage(url: item.cardBackdropURL, contentMode: .fill) {
                                            ShimmerView()
                                        }
                                        .frame(width: isCompact ? 112 : 128, height: isCompact ? 64 : 74)
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(item.displayTitle)
                                                .font(.system(size: isCompact ? 14 : 15, weight: .bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            HStack(spacing: 6) {
                                                Text(item.isTV ? "Series" : "Movie")
                                                    .font(.system(size: 11.5, weight: .semibold))
                                                    .foregroundStyle(WatchLyTheme.textMuted)
                                                if !item.year.isEmpty {
                                                    Text("• \(item.year)")
                                                        .font(.system(size: 11.5))
                                                        .foregroundStyle(WatchLyTheme.textMuted)
                                                }
                                                if !isCompact, let match = item.matchScore {
                                                    Text("\(match)% Match")
                                                        .font(.system(size: 11.5, weight: .bold))
                                                        .foregroundStyle(WatchLyTheme.matchGreen)
                                                }
                                            }
                                        }
                                        Spacer(minLength: 4)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    isSearchFocused = false
                                    onPlayItem(item)
                                } label: {
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: isCompact ? 30 : 34))
                                        .foregroundStyle(.white.opacity(0.9))
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                            }
                            .padding(isCompact ? 6 : 8)
                            .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(.white.opacity(0.07), lineWidth: 1)
                            )
                        }
                    }
                    .padding(.horizontal, hPad)
                }
            }
        }
    }

    // MARK: - Search Results Content

    private var searchResultsContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Results for “\(query)”")
                    .font(.system(size: isCompact ? 18 : 20, weight: .bold, design: .default))
                    .tracking(-0.3)
                    .foregroundStyle(.white)

                HStack(spacing: 8) {
                    ForEach(SearchMediaFilter.allCases) { option in
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) { filter = option }
                        } label: {
                            Text(option.rawValue)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(filter == option ? .black : .white.opacity(0.8))
                                .padding(.horizontal, 16)
                                .frame(height: 32)
                                .background(
                                    filter == option ? Color.white : WatchLyTheme.surfaceElevated,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, hPad)

            CatalogPosterGrid(items: filteredResults) { item in
                isSearchFocused = false
                onSelectItem(item)
            }
        }
    }

    private func performSearch(_ text: String) async {
        searching = true
        error = nil
        defer { searching = false }
        do {
            results = try await tmdb.search(text)
        } catch {
            results = []
            self.error = error.localizedDescription
        }
    }
}
