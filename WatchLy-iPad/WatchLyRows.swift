import SwiftUI

/// What every rail and card needs from the shell.
struct WatchLyCatalogContext {
    let tmdb: TMDBService
    let store: WatchLyStore
    let metrics: WatchLyGridMetrics
    var flags: WatchLyCatalogFlags
    let genreNames: [Int: String]
    let play: (MediaItem) -> Void
    let showDetails: (MediaItem) -> Void
}

// MARK: - Card Artwork

/// 16:9 artwork that always names the title: in the image itself, as a logo, or as text.
struct CardArtwork: View {
    let item: MediaItem
    let tmdb: TMDBService
    let size: CGSize
    var titleBottomInset: CGFloat = 10

    @State private var artwork: MediaCardArtwork?

    var body: some View {
        let resolved = artwork ?? tmdb.cachedCardArtwork(for: item)

        WatchLyTheme.surfaceElevated
            .overlay {
                if let resolved, let imageURL = resolved.imageURL {
                    CachedImage(
                        url: imageURL,
                        contentMode: .fill,
                        placeholder: { imagePlaceholder(isTitled: resolved.imageIncludesTitle) },
                        failure: { imagePlaceholder(isTitled: resolved.imageIncludesTitle) }
                    )
                } else {
                    titlePlaceholder
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let resolved, resolved.imageURL != nil, !resolved.imageIncludesTitle {
                    titleOverlay(logoURL: resolved.logoURL)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .task(id: item.key) {
                artwork = await tmdb.cardArtwork(for: item)
            }
    }

    // Without a title in the artwork, the overlay already names the card while the image loads
    @ViewBuilder
    private func imagePlaceholder(isTitled: Bool) -> some View {
        if isTitled {
            titlePlaceholder
        } else {
            WatchLyTheme.surfaceElevated
        }
    }

    private var titlePlaceholder: some View {
        Text(item.displayTitle)
            .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
            .foregroundStyle(WatchLyTheme.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.7)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchLyTheme.surfaceElevated)
    }

    private func titleOverlay(logoURL: URL?) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.35),
                    .init(color: .black.opacity(0.82), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            WatchLyTitleLogo(
                logoURL: logoURL,
                title: item.displayTitle,
                maxWidth: size.width * 0.58,
                maxHeight: size.height * 0.36,
                alignment: .bottomLeading
            ) {
                Text(item.displayTitle)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, titleBottomInset)
        }
    }
}

// MARK: - Card

struct ArtworkCard: View {
    let item: MediaItem
    let size: CGSize
    let context: WatchLyCatalogContext
    var resume: WatchProgress? = nil
    var onResume: (() -> Void)? = nil
    var onRemove: (() -> Void)? = nil

    var body: some View {
        let ribbon = resume == nil ? context.flags.ribbon(for: item) : nil
        let isTopTen = context.flags.isTopTen(item)
        let shape = RoundedRectangle(cornerRadius: WatchLyRadius.card, style: .continuous)

        Button {
            if let onResume {
                onResume()
            } else {
                context.showDetails(item)
            }
        } label: {
            CardArtwork(item: item, tmdb: context.tmdb, size: size, titleBottomInset: ribbon == nil ? 10 : 26)
                .overlay(alignment: .topLeading) {
                    if isTopTen { TopTenBadge() }
                }
                .overlay(alignment: .bottom) {
                    if let ribbon { CardRibbon(text: ribbon) }
                }
                .clipShape(shape)
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: WatchLyRadius.card))
        .contentShape(.contextMenuPreview, shape)
        .contextMenu {
            CardMenu(item: item, context: context, onResume: onResume, onRemove: onRemove)
        } preview: {
            CardPreview(item: item, progress: resume, context: context)
        }
        .accessibilityLabel(spokenLabel(ribbon: ribbon, isTopTen: isTopTen))
    }

    private func spokenLabel(ribbon: String?, isTopTen: Bool) -> String {
        var parts = [resume == nil ? item.displayTitle : "Resume \(item.displayTitle)"]
        if let resume {
            parts.append(contentsOf: [resume.episodeLabel, resume.timeLabel].compactMap { $0 })
        } else {
            parts.append(item.kind)
            if !item.year.isEmpty { parts.append(item.year) }
        }
        if isTopTen { parts.append("Top 10") }
        if let ribbon { parts.append(ribbon) }
        return parts.joined(separator: ", ")
    }
}

struct CardMenu: View {
    let item: MediaItem
    let context: WatchLyCatalogContext
    var onResume: (() -> Void)? = nil
    var onRemove: (() -> Void)? = nil

    var body: some View {
        Button {
            if let onResume {
                onResume()
            } else {
                context.play(item)
            }
        } label: {
            Label(context.store.progressFor(item) == nil ? "Play" : "Resume", systemImage: "play.fill")
        }
        Button {
            context.showDetails(item)
        } label: {
            Label("More Info", systemImage: "info.circle")
        }
        Divider()
        Button {
            context.store.toggleSaved(item)
        } label: {
            context.store.isSaved(item)
                ? Label("Remove from My List", systemImage: "checkmark")
                : Label("Add to My List", systemImage: "plus")
        }
        Button {
            context.store.toggleLiked(item)
        } label: {
            context.store.isLiked(item)
                ? Label("Remove Like", systemImage: "hand.thumbsup.fill")
                : Label("Like", systemImage: "hand.thumbsup")
        }
        if let onRemove {
            Divider()
            Button(role: .destructive, action: onRemove) {
                Label(context.store.progressFor(item)?.isFinished == true ? "Remove from Watch History" : "Remove from Continue Watching", systemImage: "xmark")
            }
        }
    }
}

/// The facts shown above the long-press menu. The menu below it holds the actions.
private struct CardPreview: View {
    let item: MediaItem
    let progress: WatchProgress?
    let context: WatchLyCatalogContext

    @State private var loadedDetail: MediaDetail?

    private var detail: MediaDetail? {
        loadedDetail ?? context.tmdb.cachedDetails(for: item)
    }

    var body: some View {
        let width = min(360, context.metrics.width - 48)

        VStack(alignment: .leading, spacing: 0) {
            CardArtwork(item: item, tmdb: context.tmdb, size: CGSize(width: width, height: (width * 9 / 16).rounded()))

            VStack(alignment: .leading, spacing: 11) {
                if let progress {
                    progressLines(progress)
                } else {
                    factLines
                }
            }
            .padding(15)
        }
        .frame(width: width, alignment: .leading)
        .background(WatchLyTheme.surface)
        .task(id: item.key) {
            loadedDetail = try? await context.tmdb.details(for: item)
        }
    }

    private func progressLines(_ progress: WatchProgress) -> some View {
        Group {
            Text(progress.episodeLabel ?? item.displayTitle)
                .watchLyFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .lineLimit(2)

            HStack(spacing: 10) {
                WatchedBar(progress: progress.progress, height: 2, track: WatchLyTheme.textMuted)
                if let time = progress.timeLabel {
                    Text(time)
                        .watchLyFont(size: 13.5, weight: .medium, relativeTo: .footnote)
                        .monospacedDigit()
                        .foregroundStyle(WatchLyTheme.textSecondary)
                }
            }
        }
    }

    private var factLines: some View {
        Group {
            HStack(spacing: 8) {
                Text(item.isTV ? "Series" : "Movie")
                if let age = detail?.certification {
                    AgeRatingBox(text: age)
                }
                if let length = detail?.lengthLabel {
                    Text(length)
                } else if !item.year.isEmpty {
                    Text(item.year)
                }
            }
            .watchLyFont(size: 14, relativeTo: .subheadline)
            .foregroundStyle(WatchLyTheme.textSecondary)
            .lineLimit(1)

            DottedList(values: genres)
        }
    }

    private var genres: [String] {
        let names = detail?.genres?.map(\.name) ?? (item.genreIds ?? []).compactMap { context.genreNames[$0] }
        return Array(names.prefix(3))
    }
}

struct DottedList: View {
    let values: [String]
    var size: CGFloat = 14

    var body: some View {
        HStack(spacing: 7) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                if index > 0 {
                    Circle()
                        .fill(WatchLyTheme.textMuted)
                        .frame(width: 4, height: 4)
                        .accessibilityHidden(true)
                }
                Text(value)
            }
        }
        .watchLyFont(size: size, relativeTo: .subheadline)
        .foregroundStyle(WatchLyTheme.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

// MARK: - Rails

struct ArtworkRail: View {
    let title: String
    let items: [MediaItem]
    let context: WatchLyCatalogContext
    var loadMoreFailed = false
    /// Called as the last titles scroll into view; nil once there is nothing left to load.
    var onLoadMore: (() -> Void)? = nil

    var body: some View {
        let size = CGSize(width: context.metrics.cardWidth, height: context.metrics.cardHeight)

        RailSection(title: title, metrics: context.metrics) {
            ForEach(items, id: \.key) { item in
                ArtworkCard(item: item, size: size, context: context)
                    .onAppear {
                        if items.suffix(4).contains(where: { $0.key == item.key }) && !loadMoreFailed { onLoadMore?() }
                    }
            }

            if let onLoadMore {
                MoreTitlesCard(size: size, hasFailed: loadMoreFailed, retry: onLoadMore)
            }
        }
    }
}

struct ContinueWatchingRail: View {
    let title: String
    let entries: [WatchProgress]
    let context: WatchLyCatalogContext
    let onResume: (WatchProgress) -> Void
    let onRemove: (WatchProgress) -> Void

    var body: some View {
        let size = CGSize(width: context.metrics.cardWidth, height: context.metrics.cardHeight)

        RailSection(title: title, metrics: context.metrics) {
            ForEach(entries) { entry in
                VStack(spacing: 0) {
                    ArtworkCard(
                        item: entry.item,
                        size: size,
                        context: context,
                        resume: entry,
                        onResume: { onResume(entry) },
                        onRemove: { onRemove(entry) }
                    )
                    WatchedBar(progress: entry.progress)
                        .frame(width: size.width * 0.6)
                        .padding(.top, 5)
                    footer(for: entry)
                }
                .frame(width: size.width)
            }
        }
    }

    // Touch has no hover, so the options need a control of their own instead of only a long press
    private func footer(for entry: WatchProgress) -> some View {
        HStack(spacing: 4) {
            Text(entry.episodeLabel ?? entry.timeLabel ?? entry.item.displayTitle)
                .watchLyFont(size: 13.5, relativeTo: .footnote)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .lineLimit(1)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Menu {
                CardMenu(
                    item: entry.item,
                    context: context,
                    onResume: { onResume(entry) },
                    onRemove: { onRemove(entry) }
                )
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .frame(width: WatchLyTheme.minTapTarget, height: WatchLyTheme.minTapTarget, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(entry.item.displayTitle)")
        }
    }
}

struct TopTenRail: View {
    let title: String
    let items: [MediaItem]
    let context: WatchLyCatalogContext
    var hasFilledNumerals = false

    var body: some View {
        let cellWidth = context.metrics.cardWidth
        let posterSize = CGSize(width: (cellWidth / 2).rounded(), height: (cellWidth * 0.75).rounded())

        RailSection(title: title, metrics: context.metrics) {
            ForEach(Array(items.prefix(10).enumerated()), id: \.element.key) { index, item in
                TopTenCell(
                    rank: index + 1,
                    item: item,
                    cellWidth: cellWidth,
                    posterSize: posterSize,
                    hasFilledNumeral: hasFilledNumerals,
                    context: context
                )
            }
        }
    }
}

private struct TopTenCell: View {
    let rank: Int
    let item: MediaItem
    /// The widest a cell gets; one with a narrow numeral hugs it instead of leaving a gap.
    let cellWidth: CGFloat
    let posterSize: CGSize
    let hasFilledNumeral: Bool
    let context: WatchLyCatalogContext

    var body: some View {
        let ribbon = context.flags.ribbon(for: item)
        let overlap: CGFloat = 12
        let slot = CGSize(width: cellWidth - posterSize.width + overlap, height: posterSize.height - 6)
        let numeralWidth = RankNumeralShape.drawnWidth(rank: rank, in: slot)

        Button {
            context.showDetails(item)
        } label: {
            ZStack(alignment: .leading) {
                RankNumeral(rank: rank, isFilled: hasFilledNumeral)
                    .frame(width: numeralWidth, height: slot.height)

                WatchLyTheme.surfaceElevated
                    .overlay {
                        CachedImage(
                            url: item.posterURL,
                            contentMode: .fill,
                            placeholder: { posterTitle },
                            failure: { posterTitle }
                        )
                    }
                    .frame(width: posterSize.width, height: posterSize.height)
                    .overlay(alignment: .bottom) {
                        if let ribbon { CardRibbon(text: ribbon) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.card, style: .continuous))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: numeralWidth - overlap + posterSize.width, height: posterSize.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: WatchLyRadius.card))
        .contextMenu {
            CardMenu(item: item, context: context)
        } preview: {
            CardPreview(item: item, progress: nil, context: context)
        }
        .accessibilityLabel(["Number \(rank)", item.displayTitle, ribbon].compactMap { $0 }.joined(separator: ", "))
    }

    private var posterTitle: some View {
        Text(item.displayTitle)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(WatchLyTheme.textSecondary)
            .multilineTextAlignment(.center)
            .lineLimit(4)
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchLyTheme.surfaceElevated)
    }
}

private struct RailSection<Content: View>: View {
    let title: String
    let metrics: WatchLyGridMetrics
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .watchLyFont(size: metrics.headingSize, weight: .semibold, relativeTo: .title3)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, metrics.sidePadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: metrics.gap) {
                    content()
                }
                .scrollTargetLayout()
                // Room for the focus ring, which the scroll view would otherwise clip
                .padding(.vertical, 4)
            }
            .contentMargins(.horizontal, metrics.sidePadding, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
        }
    }
}

/// The end of a row that has more to load: a spinner while titles arrive, or a retry if they did not.
private struct MoreTitlesCard: View {
    let size: CGSize
    let hasFailed: Bool
    let retry: () -> Void

    var body: some View {
        if hasFailed {
            Button(action: retry) {
                VStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 20, weight: .semibold))
                        .accessibilityHidden(true)
                    Text(loadFailedTitle)
                        .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 10)
                }
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: size.width, height: size.height)
                .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: WatchLyRadius.card, style: .continuous))
            }
            .buttonStyle(WatchLyControlStyle(cornerRadius: WatchLyRadius.card))
        } else {
            ProgressView()
                .frame(width: size.width / 2, height: size.height)
                .accessibilityLabel("Loading more titles")
        }
    }
}

private let loadFailedTitle = "Could not load more. Try again"

// MARK: - Grid

struct ArtworkGrid: View {
    let items: [MediaItem]
    let context: WatchLyCatalogContext
    var loadMoreFailed = false
    /// Called as the last titles scroll into view; nil once there is nothing left to load.
    var onLoadMore: (() -> Void)? = nil

    var body: some View {
        let metrics = context.metrics
        let size = CGSize(width: metrics.gridCardWidth, height: (metrics.gridCardWidth * 9 / 16).rounded())
        let columns = Array(
            repeating: GridItem(.fixed(size.width), spacing: metrics.gap, alignment: .top),
            count: metrics.gridColumns
        )

        VStack(spacing: 28) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: metrics.isCompact ? 10 : 16) {
                ForEach(items, id: \.key) { item in
                    ArtworkCard(item: item, size: size, context: context)
                        .onAppear {
                            // Two rows ahead, so the next page is usually there before the reader is
                            if items.suffix(metrics.gridColumns * 2).contains(where: { $0.key == item.key }) && !loadMoreFailed {
                                onLoadMore?()
                            }
                        }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let onLoadMore {
                if loadMoreFailed {
                    WatchLyActionButton(title: loadFailedTitle, isPrimary: false, action: onLoadMore)
                } else {
                    ProgressView()
                        .frame(height: 44)
                        .accessibilityLabel("Loading more titles")
                }
            }
        }
        .padding(.horizontal, metrics.sidePadding)
    }
}

// MARK: - Genre and Country Shelves

/// A Home row described by TMDB discover filters and loaded only once it scrolls into view.
struct WatchLyShelf: Identifiable {
    let title: String
    let type: String
    let filters: [String: String]

    var id: String { title }

    private static func movies(_ title: String, _ filters: [String: String]) -> WatchLyShelf {
        WatchLyShelf(title: title, type: "movie", filters: filters)
    }

    private static func series(_ title: String, _ filters: [String: String]) -> WatchLyShelf {
        WatchLyShelf(title: title, type: "tv", filters: filters)
    }

    // Numbers are TMDB ids for genres, networks, and companies
    static let home: [WatchLyShelf] = [
        movies("Action Movies", ["with_genres": "28"]),
        series("Korean Dramas", ["with_genres": "18", "with_original_language": "ko"]),
        movies("Horror Movies", ["with_genres": "27"]),
        series("Series from Netflix", ["with_networks": "213"]),
        movies("Comedy Movies", ["with_genres": "35"]),
        series("Crime Series", ["with_genres": "80"]),
        movies("Marvel Studios Movies", ["with_companies": "420"]),
        series("Chinese Dramas", ["with_genres": "18", "with_original_language": "zh"]),
        movies("Science Fiction Movies", ["with_genres": "878"]),
        series("Series from HBO", ["with_networks": "49"]),
        movies("Romance Movies", ["with_genres": "10749"]),
        movies("Korean Movies", ["with_original_language": "ko"]),
        series("Sci-Fi & Fantasy Series", ["with_genres": "10765"]),
        movies("Animated Movies", ["with_genres": "16"]),
        movies("Thriller Movies", ["with_genres": "53"]),
        series("Series from Disney+", ["with_networks": "2739"]),
        movies("Hindi Movies", ["with_original_language": "hi"]),
        series("Comedy Series", ["with_genres": "35"]),
        movies("Adventure Movies", ["with_genres": "12"]),
        series("Thai Series", ["with_original_language": "th"]),
        movies("Family Movies", ["with_genres": "10751"]),
        series("Turkish Dramas", ["with_genres": "18", "with_original_language": "tr"]),
        movies("Movies from the 2000s", ["primary_release_date.gte": "2000-01-01", "primary_release_date.lte": "2009-12-31"]),
        movies("Movies from the 1990s", ["primary_release_date.gte": "1990-01-01", "primary_release_date.lte": "1999-12-31"]),
        series("Reality Series", ["with_genres": "10764"]),
        movies("Documentaries", ["with_genres": "99"])
    ]
}

@MainActor
final class WatchLyShelfModel: ObservableObject {
    struct Shelf {
        var items: [MediaItem] = []
        var page = 0
        var isLoading = false
        var hasFailed = false
        var hasMore = true
    }

    @Published private(set) var shelves: [String: Shelf] = [:]
    @Published private(set) var generation = 0

    func reset() {
        shelves = [:]
        generation += 1
    }

    // Runs outside the row's own task, so scrolling past a row does not cancel its request
    func loadNextPage(of shelf: WatchLyShelf, from tmdb: TMDBService) {
        var state = shelves[shelf.id] ?? Shelf()
        guard !state.isLoading, state.hasMore else { return }
        state.isLoading = true
        state.hasFailed = false
        shelves[shelf.id] = state

        let startedIn = generation
        let page = state.page + 1
        Task {
            let result = try? await tmdb.discover(shelf.type, filters: shelf.filters, page: page)
            guard generation == startedIn, var state = shelves[shelf.id] else { return }
            state.isLoading = false
            if let result {
                var seen = Set(state.items.map(\.key))
                state.items += result.filter { seen.insert($0.key).inserted }
                state.page = page
                state.hasMore = result.count >= 20
            } else {
                state.hasFailed = true
            }
            shelves[shelf.id] = state
        }
    }
}

struct ShelfRail: View {
    let shelf: WatchLyShelf
    let context: WatchLyCatalogContext
    @ObservedObject var model: WatchLyShelfModel

    var body: some View {
        let state = model.shelves[shelf.id] ?? WatchLyShelfModel.Shelf()
        let size = CGSize(width: context.metrics.cardWidth, height: context.metrics.cardHeight)

        Group {
            if !state.items.isEmpty {
                ArtworkRail(
                    title: shelf.title,
                    items: state.items,
                    context: context,
                    loadMoreFailed: state.hasFailed,
                    onLoadMore: state.hasMore ? { model.loadNextPage(of: shelf, from: context.tmdb) } : nil
                )
            } else if state.hasFailed {
                RailSection(title: shelf.title, metrics: context.metrics) {
                    MoreTitlesCard(size: size, hasFailed: true) {
                        model.loadNextPage(of: shelf, from: context.tmdb)
                    }
                }
            } else if state.page == 0 {
                RailSection(title: shelf.title, metrics: context.metrics) {
                    ForEach(0..<6, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: WatchLyRadius.card, style: .continuous)
                            .fill(WatchLyTheme.surfaceElevated)
                            .frame(width: size.width, height: size.height)
                    }
                    .accessibilityHidden(true)
                }
            }
        }
        .task(id: model.generation) {
            if state.page == 0 && !state.hasFailed {
                model.loadNextPage(of: shelf, from: context.tmdb)
            }
        }
    }
}

// MARK: - Loading Skeleton

struct HomeLoadingSkeleton: View {
    let metrics: WatchLyGridMetrics
    let heroSize: CGSize

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            ShimmerView()
                .frame(width: heroSize.width, height: heroSize.height)
                .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.hero, style: .continuous))

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    ShimmerView()
                        .frame(width: 180, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.tag))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: metrics.gap) {
                            ForEach(0..<6, id: \.self) { _ in
                                ShimmerView()
                                    .frame(width: metrics.cardWidth, height: metrics.cardHeight)
                                    .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.card, style: .continuous))
                            }
                        }
                    }
                    .scrollDisabled(true)
                    .scrollClipDisabled()
                }
            }
        }
        .padding(.horizontal, metrics.sidePadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading catalog")
    }
}
