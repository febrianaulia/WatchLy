import SwiftUI

// MARK: - 1. Continue Watching Row (Portrait 2:3 Posters + Floating Glass Play Card + Progress Bar)

struct ContinueWatchingRow: View {
    let entries: [WatchProgress]
    let onResume: (WatchProgress) -> Void
    let onInfo: (MediaItem) -> Void
    let onRemove: (WatchProgress) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var hoveredID: String?
    @State private var scrollIndex = 0

    private var isCompact: Bool { sizeClass == .compact }
    private var hPad: CGFloat { isCompact ? 16 : 36 }

    private var highlightedID: String? {
        if let hoveredID, entries.contains(where: { $0.id == hoveredID }) {
            return hoveredID
        }
        return entries.first?.id
    }

    private var maxScrollIndex: Int {
        max(0, entries.count - 3)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 10 : 12) {
            Text("Continue Watching")
                .font(.system(size: isCompact ? 18.5 : 22, weight: .bold, design: .default))
                .tracking(-0.3)
                .foregroundStyle(.white)
                .padding(.horizontal, hPad)

            ScrollViewReader { proxy in
                ZStack {
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .center, spacing: isCompact ? 12 : 16) {
                            ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
                                let isActive = entry.id == highlightedID
                                ContinueWatchingPosterCard(
                                    entry: entry,
                                    isActive: isActive,
                                    isCompact: isCompact,
                                    onResume: { onResume(entry) },
                                    onInfo: { onInfo(entry.item) },
                                    onRemove: { onRemove(entry) }
                                )
                                .id(idx)
                                .zIndex(isActive ? 2 : 1)
                                .onHover { hovering in
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                        if hovering {
                                            hoveredID = entry.id
                                        } else if hoveredID == entry.id {
                                            hoveredID = nil
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, hPad)
                        .padding(.vertical, isCompact ? 10 : 14)
                    }
                    .onChange(of: scrollIndex) { _, target in
                        withAnimation(.easeInOut(duration: 0.3)) {
                            proxy.scrollTo(target, anchor: .leading)
                        }
                    }

                    // Floating Left/Right Circular Edge Navigation Arrows on iPad
                    if !isCompact {
                        HStack {
                            if scrollIndex > 0 {
                                Button {
                                    scrollIndex = max(0, scrollIndex - 3)
                                } label: {
                                    edgeScrollArrow("chevron.left")
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .padding(.leading, 14)
                                .transition(.opacity)
                            }

                            Spacer()

                            if entries.count > 4 && scrollIndex < maxScrollIndex {
                                Button {
                                    scrollIndex = min(maxScrollIndex, scrollIndex + 3)
                                } label: {
                                    edgeScrollArrow("chevron.right")
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .padding(.trailing, 14)
                                .transition(.opacity)
                            }
                        }
                        .animation(.easeOut(duration: 0.2), value: scrollIndex)
                    }
                }
            }
        }
        .onChange(of: entries.count) { _, _ in
            scrollIndex = min(scrollIndex, maxScrollIndex)
        }
    }

    private func edgeScrollArrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 1))
    }
}

private struct ContinueWatchingPosterCard: View {
    let entry: WatchProgress
    let isActive: Bool
    let isCompact: Bool
    let onResume: () -> Void
    let onInfo: () -> Void
    let onRemove: () -> Void

    private var cardWidth: CGFloat { isCompact ? 132 : 172 }
    private var cardHeight: CGFloat { isCompact ? 196 : 256 }

    var body: some View {
        ZStack {
            Button(action: onResume) {
                ZStack {
                    CachedImage(url: entry.item.posterURL ?? entry.item.cardBackdropURL, contentMode: .fill) {
                        posterFallback(entry.item.displayTitle)
                    }
                    .frame(width: cardWidth, height: cardHeight)
                    .clipped()

                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.50),
                            .init(color: .black.opacity(isActive ? 0.58 : 0.34), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // Top-Right Frosted "HD" Badge on Every Card
                    VStack {
                        HStack {
                            Spacer()
                            Text("HD")
                                .font(.system(size: isCompact ? 8.5 : 10, weight: .bold))
                                .tracking(0.3)
                                .foregroundStyle(.white.opacity(0.94))
                                .padding(.horizontal, isCompact ? 6 : 7.5)
                                .padding(.vertical, isCompact ? 2.5 : 3.5)
                                .background(.black.opacity(0.54), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .stroke(.white.opacity(0.14), lineWidth: 0.7)
                                )
                        }
                        .padding(isCompact ? 7 : 9)
                        Spacer()
                    }

                    // Centered Frosted Play Button on Active Card (lightweight for 120fps scrolling)
                    if isActive {
                        Image(systemName: "play.fill")
                            .font(.system(size: isCompact ? 15 : 18, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: 1.5)
                            .frame(width: isCompact ? 44 : 52, height: isCompact ? 44 : 52)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().fill(.white.opacity(0.18)))
                            .overlay(Circle().stroke(.white.opacity(0.32), lineWidth: 1))
                            .offset(y: isCompact ? -12 : -14)
                            .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }

                    // Flush Bottom Progress Bar inside Poster Rounded Frame
                    VStack {
                        Spacer()
                        GeometryReader { barGeo in
                            ZStack(alignment: .leading) {
                                Rectangle()
                                    .fill(.white.opacity(0.22))
                                Rectangle()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 1.0, green: 0.34, blue: 0.16),
                                                WatchLyTheme.netflixRed
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: barGeo.size.width * CGFloat(min(0.96, max(0.06, entry.progress))))
                            }
                        }
                        .frame(height: 3.5)
                    }
                }
                .frame(width: cardWidth, height: cardHeight)
            }
            .buttonStyle(.plain)

            // Floating Dark Frosted Glass Info Box on Active Card
            if isActive {
                VStack {
                    Spacer()
                    HStack(alignment: .center, spacing: 4) {
                        Button(action: onResume) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.item.displayTitle)
                                    .font(.system(size: isCompact ? 11.5 : 13.5, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(entry.overlaySubtitle)
                                    .font(.system(size: isCompact ? 10 : 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.64))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Menu {
                            Button(action: onResume) {
                                Label("Resume Watching", systemImage: "play.fill")
                            }
                            Button(action: onInfo) {
                                Label("More Info", systemImage: "info.circle")
                            }
                            Divider()
                            Button(role: .destructive, action: onRemove) {
                                Label("Remove from Row", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: isCompact ? 10.5 : 12, weight: .bold))
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: isCompact ? 20 : 24, height: 26)
                                .contentShape(Rectangle())
                        }
                    }
                    .padding(.horizontal, isCompact ? 8 : 11)
                    .padding(.vertical, isCompact ? 7 : 9)
                    .background(
                        RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                                    .fill(Color.black.opacity(0.58))
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: isCompact ? 9 : 11, style: .continuous)
                            .stroke(.white.opacity(0.18), lineWidth: 1)
                    )
                    .padding(.horizontal, isCompact ? 6 : 8)
                    .padding(.bottom, isCompact ? 8 : 10)
                }
                .frame(width: cardWidth, height: cardHeight)
                .transition(.opacity.combined(with: .offset(y: 6)))
            }
        }
        .frame(width: cardWidth, height: cardHeight)
        .clipShape(RoundedRectangle(cornerRadius: isCompact ? 10 : 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: isCompact ? 10 : 13, style: .continuous)
                .stroke(.white.opacity(isActive ? 0.24 : 0.10), lineWidth: isActive ? 1.2 : 0.8)
        )
        .shadow(
            color: .black.opacity(isActive ? 0.65 : 0.35),
            radius: isActive ? 14 : 6,
            y: isActive ? 6 : 3
        )
        .scaleEffect(isActive ? (isCompact ? 1.045 : 1.065) : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: isActive)
        .contextMenu {
            Button(action: onResume) {
                Label("Resume Watching", systemImage: "play.fill")
            }
            Button(action: onInfo) {
                Label("More Info", systemImage: "info.circle")
            }
            Divider()
            Button(role: .destructive, action: onRemove) {
                Label("Remove from Continue Watching", systemImage: "trash")
            }
        }
    }
}

// MARK: - 2. Iconic Netflix Giant-Numbered Top 10 Row

struct Top10CarouselRow: View {
    let title: String
    let items: [MediaItem]
    let onSelect: (MediaItem) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 10 : 14) {
            HStack(spacing: 8) {
                NetflixTop10Badge(compact: true)
                Text(title)
                    .font(.system(size: isCompact ? 18.5 : 21, weight: .bold, design: .default))
                    .tracking(-0.3)
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, isCompact ? 16 : 36)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .bottom, spacing: isCompact ? 14 : 20) {
                    ForEach(Array(items.prefix(10).enumerated()), id: \.element.id) { idx, item in
                        Button { onSelect(item) } label: {
                            Top10Card(rank: idx + 1, item: item, isCompact: isCompact)
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                        .hoverEffect(.lift)
                    }
                }
                .padding(.horizontal, isCompact ? 16 : 36)
                .padding(.vertical, 6)
            }
        }
    }
}

private struct Top10Card: View {
    let rank: Int
    let item: MediaItem
    let isCompact: Bool

    private var posterW: CGFloat { isCompact ? 114 : 148 }
    private var posterH: CGFloat { isCompact ? 168 : 220 }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            NetflixRankNumber(rank: rank, compact: isCompact)
                .frame(
                    width: isCompact ? (rank == 10 ? 78 : 58) : (rank == 10 ? 112 : 84),
                    alignment: .leading
                )
                .offset(x: rank == 10 ? -4 : -2, y: isCompact ? 13 : 18)

            ZStack(alignment: .topLeading) {
                CachedImage(url: item.posterURL, contentMode: .fill) {
                    posterFallback(item.displayTitle)
                }
                .frame(width: posterW, height: posterH)
                .clipped()

                Image("WatchLyLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: isCompact ? 17 : 20, height: isCompact ? 17 : 20)
                    .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                    .shadow(color: .black.opacity(0.6), radius: 4)
                    .padding(isCompact ? 6 : 8)
            }
            .frame(width: posterW, height: posterH)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(.white.opacity(0.10), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.65), radius: 10, x: -5, y: 4)
            .padding(.leading, isCompact ? (rank == 10 ? 52 : 40) : (rank == 10 ? 74 : 58))
        }
        .frame(height: posterH + 6)
    }
}

// MARK: - 3. Wide 16:9 Netflix Landscape Cinema Row

struct LandscapeCarouselRow: View {
    let title: String
    var badge: String? = nil
    let items: [MediaItem]
    var canLoadMore: Bool = false
    var isLoadingMore: Bool = false
    var onLoadMore: (() -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 10 : 14) {
            SectionRowHeader(title: title, subtitle: badge, canLoadMore: canLoadMore, isLoadingMore: isLoadingMore, onLoadMore: onLoadMore)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: isCompact ? 10 : 14) {
                    ForEach(items) { item in
                        Button { onSelect(item) } label: {
                            LandscapeCinemaCard(item: item, isCompact: isCompact)
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                        .hoverEffect(.lift)
                    }

                    if canLoadMore, let onLoadMore {
                        LoadMoreCard(
                            width: isCompact ? 116 : 140,
                            height: isCompact ? 132 : 162,
                            isLoading: isLoadingMore,
                            action: onLoadMore
                        )
                    }
                }
                .padding(.horizontal, isCompact ? 16 : 36)
                .padding(.vertical, 4)
            }
        }
    }
}

private struct LandscapeCinemaCard: View {
    let item: MediaItem
    let isCompact: Bool

    private var cardW: CGFloat { isCompact ? 236 : 288 }
    private var cardH: CGFloat { isCompact ? 132 : 162 }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CachedImage(url: item.cardBackdropURL, contentMode: .fill) {
                ShimmerView()
            }
            .frame(width: cardW, height: cardH)
            .clipped()

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.35),
                    .init(color: .black.opacity(0.55), location: 0.72),
                    .init(color: .black.opacity(0.88), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack {
                HStack {
                    Image("WatchLyLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: isCompact ? 18 : 20, height: isCompact ? 18 : 20)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .shadow(color: .black.opacity(0.6), radius: 4)
                    Spacer()
                    if let rating = item.formattedRating {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5))
                                .foregroundStyle(.yellow)
                            Text(rating)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 3.5)
                        .background(.black.opacity(0.62), in: Capsule())
                    }
                }
                Spacer()
            }
            .padding(isCompact ? 8 : 10)

            VStack(alignment: .leading, spacing: 2.5) {
                Text(item.displayTitle)
                    .font(.system(size: isCompact ? 13.5 : 15, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.75), radius: 6, y: 1)

                HStack(spacing: 6) {
                    if let match = item.matchScore {
                        Text("\(match)% Match")
                            .font(.system(size: isCompact ? 10.5 : 11.5, weight: .bold))
                            .foregroundStyle(WatchLyTheme.matchGreen)
                    }
                    if !item.year.isEmpty {
                        Text(item.year)
                            .font(.system(size: isCompact ? 10.5 : 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    Text(item.isTV ? "Series" : "Movie")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.62))
                }
            }
            .padding(isCompact ? 10 : 12)
        }
        .frame(width: cardW, height: cardH)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
    }
}

// MARK: - 4. Crisp 2:3 Tall Netflix Poster Carousel Row (Clean Artwork, Zero Clutter!)

struct PosterCarouselRow: View {
    let title: String
    var badge: String? = nil
    let items: [MediaItem]
    var canLoadMore: Bool = false
    var isLoadingMore: Bool = false
    var onLoadMore: (() -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 10 : 14) {
            SectionRowHeader(title: title, subtitle: badge, canLoadMore: canLoadMore, isLoadingMore: isLoadingMore, onLoadMore: onLoadMore)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: isCompact ? 10 : 14) {
                    ForEach(items) { item in
                        Button { onSelect(item) } label: {
                            NetflixPosterCard(item: item, showTitleFooter: !isCompact)
                                .frame(width: isCompact ? 116 : 162)
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                        .hoverEffect(.lift)
                    }

                    if canLoadMore, let onLoadMore {
                        LoadMoreCard(
                            width: isCompact ? 110 : 140,
                            height: isCompact ? 174 : 242,
                            isLoading: isLoadingMore,
                            action: onLoadMore
                        )
                    }
                }
                .padding(.horizontal, isCompact ? 16 : 36)
                .padding(.vertical, 4)
            }
        }
    }
}

struct NetflixPosterCard: View {
    let item: MediaItem
    var showTitleFooter: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .bottomLeading) {
                CachedImage(url: item.posterURL, contentMode: .fill) {
                    posterFallback(item.displayTitle)
                }
                .aspectRatio(2.0 / 3.0, contentMode: .fill)
                .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.45)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .frame(height: 54)

                HStack {
                    Spacer()
                    if let rating = item.formattedRating {
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8))
                                .foregroundStyle(.yellow)
                            Text(rating)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.68), in: Capsule())
                    }
                }
                .padding(7)
            }
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 7.5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .stroke(.white.opacity(0.09), lineWidth: 1)
            )

            if showTitleFooter {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        if let match = item.matchScore {
                            Text("\(match)%")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(WatchLyTheme.matchGreen)
                        }
                        if !item.year.isEmpty {
                            Text(item.year)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(WatchLyTheme.textMuted)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 5. Responsive Adaptive Poster Grid (3-Col Netflix iPhone, Adaptive Multi-Col iPad)

struct CatalogPosterGrid: View {
    let items: [MediaItem]
    var canLoadMore: Bool = false
    var isLoadingMore: Bool = false
    var onLoadMore: (() -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    private var columns: [GridItem] {
        if isCompact {
            return Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3)
        }
        return [GridItem(.adaptive(minimum: 158, maximum: 205), spacing: 16, alignment: .top)]
    }

    var body: some View {
        VStack(spacing: isCompact ? 20 : 28) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: isCompact ? 12 : 24) {
                ForEach(items) { item in
                    Button { onSelect(item) } label: {
                        NetflixPosterCard(item: item, showTitleFooter: !isCompact)
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .hoverEffect(.lift)
                }
            }
            .padding(.horizontal, isCompact ? 16 : 36)

            if canLoadMore, let onLoadMore {
                Button(action: onLoadMore) {
                    HStack(spacing: 10) {
                        if isLoadingMore {
                            ProgressView().tint(.white).controlSize(.small)
                        }
                        Text(isLoadingMore ? "Loading more titles..." : "Load More Titles")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .frame(height: 44)
                    .background(WatchLyTheme.surfaceElevated, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.16), lineWidth: 1))
                }
                .buttonStyle(CinemaCardButtonStyle())
                .disabled(isLoadingMore)
                .padding(.bottom, 12)
            }
        }
    }
}

// MARK: - Shared Row Helpers & Skeletons

struct SectionRowHeader: View {
    let title: String
    let subtitle: String?
    var canLoadMore: Bool = false
    var isLoadingMore: Bool = false
    var onLoadMore: (() -> Void)? = nil

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: isCompact ? 18.5 : 21, weight: .bold, design: .default))
                .tracking(-0.3)
                .foregroundStyle(.white)

            if let subtitle {
                Text(subtitle)
                    .font(.system(size: isCompact ? 10.5 : 12, weight: .bold))
                    .foregroundStyle(WatchLyTheme.netflixRed)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(WatchLyTheme.netflixRed.opacity(0.16), in: Capsule())
            }

            Spacer()

            if canLoadMore, let onLoadMore {
                Button(action: onLoadMore) {
                    HStack(spacing: 5) {
                        if isLoadingMore {
                            ProgressView().controlSize(.mini).tint(.white)
                        }
                        Text("Explore More")
                            .font(.system(size: isCompact ? 12 : 13, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(.white.opacity(0.72))
                }
                .buttonStyle(.plain)
                .disabled(isLoadingMore)
            }
        }
        .padding(.horizontal, isCompact ? 16 : 36)
    }
}

private struct LoadMoreCard: View {
    let width: CGFloat
    let height: CGFloat
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Text(isLoading ? "Loading" : "Load More")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white.opacity(0.82))
            }
            .frame(width: width, height: height)
            .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))
            )
        }
        .buttonStyle(CinemaCardButtonStyle())
        .disabled(isLoading)
    }
}

private func posterFallback(_ title: String) -> some View {
    ZStack {
        LinearGradient(
            colors: [WatchLyTheme.surfaceElevated, WatchLyTheme.surface],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        VStack(spacing: 8) {
            Image("WatchLyLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 28, height: 28)
                .opacity(0.4)
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 8)
        }
    }
}

// MARK: - Netflix Dark Shimmer Loading Skeleton

struct HomeLoadingSkeleton: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isCompact: Bool { sizeClass == .compact }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 24 : 34) {
            ShimmerView()
                .frame(height: isCompact ? 470 : 540)

            ForEach(0..<3, id: \.self) { rowIdx in
                VStack(alignment: .leading, spacing: 12) {
                    ShimmerView()
                        .frame(width: isCompact ? 160 : 210, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .padding(.horizontal, isCompact ? 16 : 36)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: isCompact ? 10 : 14) {
                            ForEach(0..<5, id: \.self) { _ in
                                ShimmerView()
                                    .frame(
                                        width: rowIdx == 0 ? (isCompact ? 236 : 288) : (isCompact ? 116 : 162),
                                        height: rowIdx == 0 ? (isCompact ? 132 : 162) : (isCompact ? 174 : 242)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                            }
                        }
                        .padding(.horizontal, isCompact ? 16 : 36)
                    }
                }
            }
        }
    }
}

#if DEBUG
private enum WatchLyPreviewSamples {
    static let items: [MediaItem] = [
        MediaItem(id: 1, title: "Bad Day", name: nil, overview: "A thrilling race against time across the city.", posterPath: nil, backdropPath: nil, voteAverage: 7.8, releaseDate: "2026-04-12", firstAirDate: nil, mediaType: "movie", genreIds: [28, 53], originalLanguage: "en", popularity: 980),
        MediaItem(id: 2, title: "Avengers: Doomsday", name: nil, overview: "Heroes across universes unite against an existential threat.", posterPath: nil, backdropPath: nil, voteAverage: 8.6, releaseDate: "2026-05-01", firstAirDate: nil, mediaType: "movie", genreIds: [28, 878], originalLanguage: "en", popularity: 1200),
        MediaItem(id: 3, title: nil, name: "Running Man", overview: "Korea's iconic variety show full of missions and laughter.", posterPath: nil, backdropPath: nil, voteAverage: 8.1, releaseDate: nil, firstAirDate: "2010-07-11", mediaType: "tv", genreIds: [35], originalLanguage: "ko", popularity: 890),
        MediaItem(id: 4, title: "Kingsman: The Golden Circle", name: nil, overview: "An alliance of secret spy agencies faces a ruthless mastermind.", posterPath: nil, backdropPath: nil, voteAverage: 7.4, releaseDate: "2017-09-20", firstAirDate: nil, mediaType: "movie", genreIds: [28, 35], originalLanguage: "en", popularity: 720)
    ]

    static let continueWatching: [WatchProgress] = [
        WatchProgress(item: items[0], season: 1, episode: 1, episodeTitle: nil, progress: 0.34, watchedSeconds: 1800, durationSeconds: 5400, lastWatched: Date()),
        WatchProgress(item: items[1], season: 1, episode: 1, episodeTitle: nil, progress: 0.58, watchedSeconds: 3600, durationSeconds: 6200, lastWatched: Date().addingTimeInterval(-3600)),
        WatchProgress(item: items[2], season: 1, episode: 4, episodeTitle: "Mission Impossible", progress: 0.22, watchedSeconds: 900, durationSeconds: 4200, lastWatched: Date().addingTimeInterval(-7200)),
        WatchProgress(item: items[3], season: 1, episode: 1, episodeTitle: nil, progress: 0.72, watchedSeconds: 4200, durationSeconds: 5800, lastWatched: Date().addingTimeInterval(-9000))
    ]
}

#Preview("Continue Watching & Top 10", traits: .landscapeLeft) {
    ScrollView {
        VStack(alignment: .leading, spacing: 32) {
            ContinueWatchingRow(
                entries: WatchLyPreviewSamples.continueWatching,
                onResume: { _ in },
                onInfo: { _ in },
                onRemove: { _ in }
            )
            Top10CarouselRow(title: "Top 10 Movies Today", items: WatchLyPreviewSamples.items) { _ in }
        }
        .padding(.vertical, 28)
    }
    .background(WatchLyTheme.canvas)
    .preferredColorScheme(.dark)
}
#endif
