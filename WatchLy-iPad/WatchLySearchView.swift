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

/// The page under the top bar while the search field is open. The field itself lives in the bar.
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
            .padding(.top, 14)
            .padding(.bottom, 48)
            .scrollThresholdMarker()
        }
        .modifier(ScrollThresholdObserver(isScrolled: $isScrolled))
        .scrollDismissesKeyboard(.immediately)
        .background(WatchLyTheme.canvas.ignoresSafeArea())
        .task(id: Request(query: trimmedQuery, attempt: attempt)) {
            await search()
        }
    }

    // MARK: - Before Typing

    private var browse: some View {
        VStack(alignment: .leading, spacing: 30) {
            VStack(alignment: .leading, spacing: 8) {
                heading("Browse by Genre")

                WrappingRow(spacing: 8, lineSpacing: 0) {
                    categoryChip(.indonesian)
                    categoryChip(.anime)
                    ForEach(movieGenres) { genre in
                        categoryChip(.genre(genre))
                    }
                }
                .padding(.horizontal, context.metrics.sidePadding)
            }

            if !trending.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    heading("Trending This Week")
                    ArtworkGrid(items: Array(trending.prefix(context.metrics.gridColumns * 4)), context: context)
                }
            }
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .watchLyFont(size: context.metrics.headingSize, weight: .semibold, relativeTo: .title3)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, context.metrics.sidePadding)
    }

    private func categoryChip(_ pick: WatchLyCategoryPick) -> some View {
        WatchLyFilterCapsule(title: pick.title, isSelected: false) {
            onPickCategory(pick)
        }
    }

    // MARK: - Results

    private var searching: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("Searching for “\(trimmedQuery)”")
                .watchLyFont(size: 15, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 100)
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
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Text("Results for “\(loadedQuery)”")
                        .watchLyFont(size: context.metrics.headingSize, weight: .semibold, relativeTo: .title2)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)

                    if loadedQuery != trimmedQuery {
                        ProgressView().controlSize(.small)
                    }
                }
                .padding(.horizontal, context.metrics.sidePadding)

                HStack(spacing: 8) {
                    ForEach(MediaKindFilter.allCases) { option in
                        WatchLyFilterCapsule(title: option.rawValue, isSelected: filter == option) {
                            filter = option
                        }
                    }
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
                .watchLyFont(size: 22, weight: .semibold, relativeTo: .title2)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .watchLyFont(size: 15.5, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            WatchLyActionButton(title: actionTitle, action: action)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 80)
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
    let lineSpacing: CGFloat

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
                cursor = CGPoint(x: 0, y: cursor.y + rowHeight + lineSpacing)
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
