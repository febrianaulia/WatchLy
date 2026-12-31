import SwiftUI

enum WatchLyCategoryPick: Equatable {
    case indonesian
    case anime
    case genre(MediaGenre)

    var title: String {
        switch self {
        case .indonesian: return "Indonesian"
        case .anime: return "Anime"
        case .genre(let genre): return genre.name
        }
    }
}

enum MediaKindFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case movies = "Movies"
    case series = "Series"

    var id: String { rawValue }

    func apply(to items: [MediaItem]) -> [MediaItem] {
        switch self {
        case .all: return items
        case .movies: return items.filter { !$0.isTV }
        case .series: return items.filter(\.isTV)
        }
    }
}

/// The page under the nav while the search field is open. The field itself lives in the nav.
struct WatchLySearchView: View {
    private enum Phase {
        case idle
        case searching
        case loaded(query: String, items: [MediaItem])
        case failed(String)
    }

    private struct Request: Equatable {
        let query: String
        let attempt: Int
    }

    @Binding var query: String
    @Binding var isScrolled: Bool
    let trending: [MediaItem]
    let movieGenres: [MediaGenre]
    let context: WatchLyCatalogContext
    let onPickCategory: (WatchLyCategoryPick) -> Void

    @State private var phase: Phase = .idle
    @State private var filter: MediaKindFilter = .all
    @State private var attempt = 0

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            Group {
                switch phase {
                case .idle:
                    browse
                case .searching:
                    searching
                case .loaded(let query, let items):
                    results(for: query, items: items)
                case .failed(let message):
                    notice(title: "Search did not load", message: message, actionTitle: "Try Again") {
                        attempt += 1
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.top, WatchLyTheme.navHeight + 20)
            .padding(.bottom, 64)
            .scrollThresholdMarker()
        }
        .modifier(ScrollThresholdObserver(isScrolled: $isScrolled))
        .background(WatchLyTheme.canvas)
        .task(id: Request(query: trimmedQuery, attempt: attempt)) {
            await search()
        }
    }

    // MARK: - Before Typing

    private var browse: some View {
        VStack(alignment: .leading, spacing: 34) {
            WrappingRow(spacing: 10) {
                Text("Browse by genre:")
                    .watchLyFont(size: 15, relativeTo: .body)
                    .foregroundStyle(WatchLyTheme.textMuted)
                    .frame(height: 42)
                    .padding(.trailing, 4)
                    .accessibilityAddTraits(.isHeader)

                categoryChip(.indonesian)
                categoryChip(.anime)
                ForEach(movieGenres) { genre in
                    categoryChip(.genre(genre))
                }
            }
            .padding(.horizontal, context.metrics.sidePadding)

            if !trending.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Trending This Week")
                        .watchLyFont(size: 21, weight: .semibold, relativeTo: .title3)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, context.metrics.sidePadding)

                    ArtworkGrid(items: Array(trending.prefix(context.metrics.gridColumns * 3)), context: context)
                }
            }
        }
    }

    private func categoryChip(_ pick: WatchLyCategoryPick) -> some View {
        Button {
            onPickCategory(pick)
        } label: {
            Text(pick.title)
                .watchLyFont(size: 15, weight: .medium, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(height: 42)
                .overlay(Capsule().strokeBorder(WatchLyTheme.borderInteractive, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 21))
    }

    // MARK: - Results

    private var searching: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("Searching for “\(trimmedQuery)”")
                .watchLyFont(size: 14, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 130)
    }

    @ViewBuilder
    private func results(for loadedQuery: String, items: [MediaItem]) -> some View {
        let displayed = filter.apply(to: items)

        if items.isEmpty {
            notice(
                title: "No titles match “\(loadedQuery)”",
                message: "Check the spelling, or try the original title.",
                actionTitle: "Clear search"
            ) {
                query = ""
            }
        } else {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 15) {
                    Text("Results for “\(loadedQuery)”")
                        .watchLyFont(size: 21, weight: .semibold, relativeTo: .title2)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)

                    HStack(spacing: 6) {
                        ForEach(MediaKindFilter.allCases) { option in
                            WatchLyFilterCapsule(title: option.rawValue, isSelected: filter == option) {
                                filter = option
                            }
                        }
                    }

                    if loadedQuery != trimmedQuery {
                        ProgressView().controlSize(.small)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, context.metrics.sidePadding)

                if displayed.isEmpty {
                    notice(
                        title: "No \(filter.rawValue.lowercased()) match “\(loadedQuery)”",
                        message: "Every match is \(filter == .movies ? "a series" : "a movie").",
                        actionTitle: "Show all matches"
                    ) {
                        filter = .all
                    }
                } else {
                    ArtworkGrid(items: displayed, context: context)
                }
            }
        }
    }

    private func notice(
        title: String,
        message: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .watchLyFont(size: 24, weight: .semibold, relativeTo: .title2)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .watchLyFont(size: 15, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            WatchLyActionButton(title: actionTitle, height: 40, action: action)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 110)
    }

    // MARK: - Loading

    private func search() async {
        let text = trimmedQuery
        guard text.count >= 2 else {
            phase = .idle
            return
        }

        // Earlier results stay up while the next ones load, so the grid does not blink on every keystroke
        if case .loaded = phase {} else { phase = .searching }

        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }

        do {
            let items = try await context.tmdb.search(text)
            guard !Task.isCancelled else { return }
            phase = .loaded(query: text, items: items)
            AccessibilityNotification.Announcement("\(items.count) results for \(text)").post()
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(error.localizedDescription)
        }
    }
}

/// Lays chips out left to right and wraps to the next line when a row is full.
private struct WrappingRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let arrangement = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? arrangement.width, height: arrangement.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = arrange(subviews, width: bounds.width).positions
        for (subview, position) in zip(subviews, positions) {
            subview.place(
                at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                proposal: .unspecified
            )
        }
    }

    private func arrange(
        _ subviews: Subviews,
        width: CGFloat
    ) -> (positions: [CGPoint], width: CGFloat, height: CGFloat) {
        var positions: [CGPoint] = []
        var cursor = CGPoint.zero
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if cursor.x > 0, cursor.x + size.width > width {
                cursor = CGPoint(x: 0, y: cursor.y + rowHeight + spacing)
                rowHeight = 0
            }
            positions.append(cursor)
            widest = max(widest, cursor.x + size.width)
            cursor.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (positions, widest, cursor.y + rowHeight)
    }
}
