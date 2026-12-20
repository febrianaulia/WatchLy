import SwiftUI

// MARK: - 1. Continue Watching Row (Portrait 2:3 Posters + Floating Glass Play Card + Progress Bar)

struct ContinueWatchingRow: View {
    let entries: [WatchProgress]
    let onResume: (WatchProgress) -> Void
    let onInfo: (MediaItem) -> Void
    let onRemove: (WatchProgress) -> Void

    @State private var hoveredID: String?

    private let isCompact = false
    private let hPad: CGFloat = 36

    private var highlightedID: String? {
        if let hoveredID, entries.contains(where: { $0.id == hoveredID }) {
            return hoveredID
        }
        return entries.first?.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Continue Watching")
                .font(.system(size: 22, weight: .bold, design: .default))
                .tracking(-0.3)
                .foregroundStyle(.white)
                .padding(.horizontal, hPad)

            MacHorizontalArrowScrollView {
                LazyHStack(alignment: .center, spacing: 16) {
                    ForEach(entries) { entry in
                        let isActive = entry.id == highlightedID
                        ContinueWatchingPosterCard(
                            entry: entry,
                            isActive: isActive,
                            isCompact: isCompact,
                            onResume: { onResume(entry) },
                            onInfo: { onInfo(entry.item) },
                            onRemove: { onRemove(entry) }
                        )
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
                .padding(.vertical, 14)
            }
        }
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

                    // Top-Right Cinema Gold "4K" Badge on Every Card
                    VStack {
                        HStack {
                            Spacer()
                            Text("4K")
                                .font(.system(size: isCompact ? 9 : 10.5, weight: .heavy))
                                .tracking(0.5)
                                .foregroundStyle(WatchLyTheme.gold4K)
                                .padding(.horizontal, isCompact ? 6.5 : 8)
                                .padding(.vertical, isCompact ? 2.5 : 3.5)
                                .background(.black.opacity(0.64), in: Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(WatchLyTheme.gold4K.opacity(0.45), lineWidth: 0.9)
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
    var onPlay: ((MediaItem) -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @State private var hoveredID: String?

    private var displayedItems: [MediaItem] { Array(items.prefix(10)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                NetflixTop10Badge(compact: true)
                Text(title)
                    .font(.system(size: 21, weight: .bold, design: .default))
                    .tracking(-0.3)
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 36)

            MacHorizontalArrowScrollView {
                LazyHStack(alignment: .bottom, spacing: 20) {
                    ForEach(Array(displayedItems.enumerated()), id: \.element.id) { idx, item in
                        let cardID = "\(item.tmdbType)-\(item.id)"
                        let isHovered = hoveredID == cardID
                        Top10Card(
                            rank: idx + 1,
                            item: item,
                            isHovered: isHovered,
                            onPlay: onPlay.map { fn in { fn(item) } },
                            onSelect: { onSelect(item) }
                        )
                        .zIndex(isHovered ? 10 : 1)
                        .onHover { hovering in
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                                if hovering {
                                    hoveredID = cardID
                                    NSCursor.pointingHand.push()
                                } else if hoveredID == cardID {
                                    hoveredID = nil
                                    NSCursor.pop()
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 14)
            }
        }
    }
}

private struct Top10Card: View {
    let rank: Int
    let item: MediaItem
    let isHovered: Bool
    let onPlay: (() -> Void)?
    let onSelect: () -> Void

    private let posterW: CGFloat = 160
    private let posterH: CGFloat = 236

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            NetflixRankNumber(rank: rank, compact: false)
                .frame(
                    width: rank == 10 ? 148 : 88,
                    alignment: .leading
                )
                .offset(x: rank == 10 ? -6 : -2, y: 18)

            ZStack {
                CachedImage(url: item.posterURL, contentMode: .fill) {
                    posterFallback(item.displayTitle)
                }
                .frame(width: posterW, height: posterH)
                .clipped()

                // WatchLy corner logo (fades out cleanly on hover to spotlight HD + Play + Title card)
                VStack {
                    HStack {
                        Image("WatchLyLogo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 20, height: 20)
                            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                            .shadow(color: .black.opacity(0.6), radius: 4)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(8)
                .opacity(isHovered ? 0 : 1)

                // Signature Frosted Hover Overlay (HD Pill + Centered Play Circle + Floating Frosted Title Card)
                PosterCinemaHoverOverlay(
                    item: item,
                    isHovered: isHovered,
                    onPlay: onPlay ?? onSelect
                )
            }
            .frame(width: posterW, height: posterH)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(.white.opacity(isHovered ? 0.34 : 0.10), lineWidth: isHovered ? 1.2 : 1)
            )
            .shadow(
                color: .black.opacity(isHovered ? 0.78 : 0.60),
                radius: isHovered ? 18 : 10,
                x: -4,
                y: isHovered ? 8 : 4
            )
            .scaleEffect(isHovered ? 1.055 : 1.0)
            .padding(.leading, rank == 10 ? 96 : 60)
            .contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
        }
        .frame(height: posterH + 10)
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: isHovered)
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
    var onPlay: ((MediaItem) -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @State private var hoveredID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionRowHeader(title: title, subtitle: badge, canLoadMore: canLoadMore, isLoadingMore: isLoadingMore, onLoadMore: onLoadMore)

            MacHorizontalArrowScrollView {
                LazyHStack(spacing: 14) {
                    ForEach(items) { item in
                        let cardID = "\(item.tmdbType)-\(item.id)"
                        let isHovered = hoveredID == cardID
                        LandscapeCinemaCard(
                            item: item,
                            isHovered: isHovered,
                            onPlay: onPlay.map { fn in { fn(item) } },
                            onSelect: { onSelect(item) }
                        )
                        .zIndex(isHovered ? 10 : 1)
                        .onHover { hovering in
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                                if hovering {
                                    hoveredID = cardID
                                    NSCursor.pointingHand.push()
                                } else if hoveredID == cardID {
                                    hoveredID = nil
                                    NSCursor.pop()
                                }
                            }
                        }
                    }

                    if canLoadMore, let onLoadMore {
                        LoadMoreCard(
                            width: 140,
                            height: 162,
                            isLoading: isLoadingMore,
                            action: onLoadMore
                        )
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 10)
            }
        }
    }
}

private struct LandscapeCinemaCard: View {
    let item: MediaItem
    let isHovered: Bool
    let onPlay: (() -> Void)?
    let onSelect: () -> Void

    private let cardW: CGFloat = 288
    private let cardH: CGFloat = 162

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            CachedImage(url: item.cardBackdropURL, contentMode: .fill) {
                ShimmerView()
            }
            .frame(width: cardW, height: cardH)
            .clipped()

            LinearGradient(
                stops: [
                    .init(color: isHovered ? .black.opacity(0.18) : .clear, location: 0.0),
                    .init(color: .black.opacity(isHovered ? 0.48 : 0.45), location: 0.65),
                    .init(color: .black.opacity(0.90), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Centered Frosted Play Circle on Hover
            if isHovered {
                ZStack {
                    Button {
                        (onPlay ?? onSelect)()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .overlay(Circle().fill(Color.white.opacity(0.14)))
                                .overlay(Circle().stroke(.white.opacity(0.55), lineWidth: 1.2))
                                .frame(width: 46, height: 46)
                                .shadow(color: .black.opacity(0.45), radius: 10, y: 3)

                            Image(systemName: "play.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .offset(x: 1.5)
                        }
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .offset(y: -12)
                .transition(.scale(scale: 0.85).combined(with: .opacity))
            }

            VStack {
                HStack {
                    Image("WatchLyLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .shadow(color: .black.opacity(0.6), radius: 4)
                    Spacer()
                    if isHovered {
                        Text("4K")
                            .font(.system(size: 10.5, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(WatchLyTheme.gold4K)
                            .padding(.horizontal, 8.5)
                            .padding(.vertical, 3.5)
                            .background(Color.black.opacity(0.68), in: Capsule())
                            .overlay(Capsule().stroke(WatchLyTheme.gold4K.opacity(0.48), lineWidth: 0.9))
                            .transition(.opacity)
                    } else if let rating = item.formattedRating {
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
            .padding(10)

            VStack(alignment: .leading, spacing: 2.5) {
                Text(item.displayTitle)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.75), radius: 6, y: 1)

                HStack(spacing: 6) {
                    if let match = item.matchScore {
                        Text("\(match)% Match")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(WatchLyTheme.matchGreen)
                    }
                    if !item.year.isEmpty {
                        Text(item.year)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    Text(item.isTV ? "Series" : "Movie")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.62))
                }
            }
            .padding(12)
        }
        .frame(width: cardW, height: cardH)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(.white.opacity(isHovered ? 0.32 : 0.10), lineWidth: isHovered ? 1.2 : 1)
        )
        .shadow(color: .black.opacity(isHovered ? 0.65 : 0.35), radius: isHovered ? 16 : 6, y: isHovered ? 7 : 3)
        .scaleEffect(isHovered ? 1.04 : 1.0)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isHovered)
    }
}

// MARK: - 4. Crisp 2:3 Tall Netflix Poster Carousel Row (With Signature Frosted Hover Card)

struct PosterCarouselRow: View {
    let title: String
    var badge: String? = nil
    let items: [MediaItem]
    var canLoadMore: Bool = false
    var isLoadingMore: Bool = false
    var onLoadMore: (() -> Void)? = nil
    var onPlay: ((MediaItem) -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @State private var hoveredID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionRowHeader(title: title, subtitle: badge, canLoadMore: canLoadMore, isLoadingMore: isLoadingMore, onLoadMore: onLoadMore)

            MacHorizontalArrowScrollView(verticalOffset: -18) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(items) { item in
                        let cardID = "\(item.tmdbType)-\(item.id)"
                        let isHovered = hoveredID == cardID
                        NetflixPosterCard(
                            item: item,
                            showTitleFooter: true,
                            isHovered: isHovered,
                            onPlay: onPlay.map { fn in { fn(item) } },
                            onSelect: { onSelect(item) }
                        )
                        .frame(width: 170)
                        .zIndex(isHovered ? 10 : 1)
                        .onHover { hovering in
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                                if hovering {
                                    hoveredID = cardID
                                    NSCursor.pointingHand.push()
                                } else if hoveredID == cardID {
                                    hoveredID = nil
                                    NSCursor.pop()
                                }
                            }
                        }
                    }

                    if canLoadMore, let onLoadMore {
                        LoadMoreCard(
                            width: 140,
                            height: 255,
                            isLoading: isLoadingMore,
                            action: onLoadMore
                        )
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 12)
            }
        }
    }
}

// MARK: - Pixel-Exact Native macOS Horizontal Carousel with Left/Right Arrows

struct MacHorizontalArrowScrollView<Content: View>: View {
    var verticalOffset: CGFloat = 0
    var compactArrows: Bool = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(macOS 15.0, *) {
            MacModernArrowScrollView(
                verticalOffset: verticalOffset,
                compactArrows: compactArrows,
                content: content
            )
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                content()
            }
        }
    }
}

@available(macOS 15.0, *)
private struct MacModernArrowScrollView<Content: View>: View {
    let verticalOffset: CGFloat
    let compactArrows: Bool
    @ViewBuilder let content: () -> Content

    private final class ScrollMetricsBox {
        var offsetX: CGFloat = 0
        var containerWidth: CGFloat = 0
        var contentWidth: CGFloat = 0
        var maxOffsetX: CGFloat { max(0, contentWidth - containerWidth) }
    }

    private struct RawGeometry: Equatable {
        let offsetX: CGFloat
        let containerWidth: CGFloat
        let contentWidth: CGFloat
    }

    @State private var position = ScrollPosition(x: 0)
    @State private var metricsBox = ScrollMetricsBox()
    @State private var canScrollLeft = false
    @State private var canScrollRight = false
    @State private var isRowHovered = false

    var body: some View {
        ZStack {
            ScrollView(.horizontal, showsIndicators: false) {
                content()
            }
            .scrollPosition($position)
            .onScrollGeometryChange(for: RawGeometry.self) { geo in
                RawGeometry(
                    offsetX: max(0, geo.contentOffset.x + geo.contentInsets.leading),
                    containerWidth: geo.containerSize.width,
                    contentWidth: geo.contentSize.width
                )
            } action: { _, geo in
                metricsBox.offsetX = geo.offsetX
                metricsBox.containerWidth = geo.containerWidth
                metricsBox.contentWidth = geo.contentWidth
                let maxX = metricsBox.maxOffsetX
                let nextLeft = geo.offsetX > 10
                let nextRight = maxX > 10 && geo.offsetX < (maxX - 10)
                if canScrollLeft != nextLeft {
                    canScrollLeft = nextLeft
                }
                if canScrollRight != nextRight {
                    canScrollRight = nextRight
                }
            }

            MacCarouselEdgeArrows(
                canScrollLeft: canScrollLeft,
                canScrollRight: canScrollRight,
                rowHovered: isRowHovered,
                verticalOffset: verticalOffset,
                compact: compactArrows,
                onLeft: { scrollBy(direction: -1) },
                onRight: { scrollBy(direction: 1) }
            )
        }
        .onHover { isRowHovered = $0 }
    }

    private func scrollBy(direction: CGFloat) {
        let maxX = metricsBox.maxOffsetX
        guard maxX > 0 else { return }
        let step = max(320, metricsBox.containerWidth * 0.72)
        let targetX = min(maxX, max(0, metricsBox.offsetX + direction * step))
        withAnimation(.easeInOut(duration: 0.36)) {
            position.scrollTo(x: targetX)
        }
    }
}

// MARK: - macOS Carousel Left/Right Navigation Arrows

struct MacCarouselEdgeArrows: View {
    let canScrollLeft: Bool
    let canScrollRight: Bool
    let rowHovered: Bool
    var verticalOffset: CGFloat = 0
    var compact: Bool = false
    let onLeft: () -> Void
    let onRight: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            if canScrollLeft {
                ZStack(alignment: .leading) {
                    LinearGradient(
                        colors: [WatchLyTheme.canvas.opacity(0.92), WatchLyTheme.canvas.opacity(0.45), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: compact ? 52 : 68)
                    .allowsHitTesting(false)

                    Button(action: onLeft) {
                        MacCarouselArrowButton(symbol: "chevron.left", compact: compact)
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .padding(.leading, 14)
                    .offset(y: verticalOffset)
                }
                .transition(.opacity)
            }

            Spacer(minLength: 0)

            if canScrollRight {
                ZStack(alignment: .trailing) {
                    LinearGradient(
                        colors: [.clear, WatchLyTheme.canvas.opacity(0.45), WatchLyTheme.canvas.opacity(0.92)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: compact ? 52 : 68)
                    .allowsHitTesting(false)

                    Button(action: onRight) {
                        MacCarouselArrowButton(symbol: "chevron.right", compact: compact)
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .padding(.trailing, 14)
                    .offset(y: verticalOffset)
                }
                .transition(.opacity)
            }
        }
        .opacity(rowHovered ? 1.0 : 0.78)
        .animation(.easeOut(duration: 0.2), value: canScrollLeft)
        .animation(.easeOut(duration: 0.2), value: canScrollRight)
        .animation(.easeOut(duration: 0.18), value: rowHovered)
    }
}

struct MacCarouselArrowButton: View {
    let symbol: String
    var compact: Bool = false
    @State private var isHovered = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: compact ? 13 : 16, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: compact ? 34 : 42, height: compact ? 34 : 42)
            .background {
                ZStack {
                    Circle().fill(.ultraThinMaterial)
                    Circle().fill(Color.black.opacity(isHovered ? 0.35 : 0.52))
                }
            }
            .overlay(
                Circle()
                    .stroke(.white.opacity(isHovered ? 0.45 : 0.22), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.60), radius: 10, y: 3)
            .scaleEffect(isHovered ? 1.10 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.80), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if isHovered {
                    isHovered = false
                    NSCursor.pop()
                }
            }
    }
}

struct NetflixPosterCard: View {
    let item: MediaItem
    var showTitleFooter: Bool = true
    var isHovered: Bool = false
    var onPlay: (() -> Void)? = nil
    var onSelect: (() -> Void)? = nil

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
                .opacity(isHovered ? 0 : 1)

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
                .opacity(isHovered ? 0 : 1)

                // Signature Frosted Hover Overlay (HD Pill + Centered Play Circle + Floating Frosted Title Card)
                PosterCinemaHoverOverlay(
                    item: item,
                    isHovered: isHovered,
                    onPlay: onPlay ?? onSelect
                )
            }
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(.white.opacity(isHovered ? 0.34 : 0.09), lineWidth: isHovered ? 1.2 : 1)
            )
            .shadow(color: .black.opacity(isHovered ? 0.72 : 0.35), radius: isHovered ? 18 : 6, y: isHovered ? 8 : 3)
            .scaleEffect(isHovered ? 1.05 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.82), value: isHovered)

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
                .opacity(isHovered ? 0.32 : 1.0)
                .animation(.easeOut(duration: 0.18), value: isHovered)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect?()
        }
    }
}

/// Reusable macOS Poster Hover Overlay matching WatchLy's signature frosted card:
/// Top-right `HD` pill + centered frosted Play circle + inset floating dark glass title card (`Title` / `Year · Movie`)
private struct PosterCinemaHoverOverlay: View {
    let item: MediaItem
    let isHovered: Bool
    let onPlay: (() -> Void)?

    private var subtitleText: String {
        let typeLabel = item.isTV ? "Series" : "Movie"
        if !item.year.isEmpty {
            return "\(item.year) · \(typeLabel)"
        }
        return typeLabel
    }

    var body: some View {
        ZStack {
            if isHovered {
                // Soft cinema scrim so the Play button and bottom glass card read crisply
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.18), location: 0.0),
                        .init(color: .black.opacity(0.10), location: 0.42),
                        .init(color: .black.opacity(0.55), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Top-right cinema gold 4K pill
                VStack {
                    HStack {
                        Spacer()
                        Text("4K")
                            .font(.system(size: 10.5, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(WatchLyTheme.gold4K)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(Color.black.opacity(0.68), in: Capsule())
                            .overlay(Capsule().stroke(WatchLyTheme.gold4K.opacity(0.50), lineWidth: 0.9))
                    }
                    Spacer()
                }
                .padding(9)

                // Centered translucent frosted glass Play circle
                Button {
                    onPlay?()
                } label: {
                    ZStack {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .overlay(Circle().fill(Color.white.opacity(0.18)))
                            .overlay(Circle().stroke(.white.opacity(0.62), lineWidth: 1.2))
                            .frame(width: 52, height: 52)
                            .shadow(color: .black.opacity(0.42), radius: 12, y: 4)

                        Image(systemName: "play.fill")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: 1.5)
                    }
                }
                .buttonStyle(CinemaCardButtonStyle())
                .offset(y: -14)
                .transition(.scale(scale: 0.82).combined(with: .opacity))

                // Inset floating dark frosted glass title card at the bottom
                VStack {
                    Spacer()
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.displayTitle)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(subtitleText)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
                    .background {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(.ultraThinMaterial)
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.black.opacity(0.54))
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(.white.opacity(0.24), lineWidth: 0.9)
                    )
                    .padding(7)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: isHovered)
    }
}

// MARK: - 5. Responsive Adaptive Poster Grid

struct CatalogPosterGrid: View {
    let items: [MediaItem]
    var canLoadMore: Bool = false
    var isLoadingMore: Bool = false
    var onLoadMore: (() -> Void)? = nil
    var onPlay: ((MediaItem) -> Void)? = nil
    let onSelect: (MediaItem) -> Void

    @State private var hoveredID: String?

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: 164, maximum: 210), spacing: 18, alignment: .top)]
    }

    var body: some View {
        VStack(spacing: 28) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
                ForEach(items) { item in
                    let cardID = "\(item.tmdbType)-\(item.id)"
                    let isHovered = hoveredID == cardID
                    NetflixPosterCard(
                        item: item,
                        showTitleFooter: true,
                        isHovered: isHovered,
                        onPlay: onPlay.map { fn in { fn(item) } },
                        onSelect: { onSelect(item) }
                    )
                    .zIndex(isHovered ? 10 : 1)
                    .onHover { hovering in
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                            if hovering {
                                hoveredID = cardID
                                NSCursor.pointingHand.push()
                            } else if hoveredID == cardID {
                                hoveredID = nil
                                NSCursor.pop()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 36)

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

    private let isCompact = false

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
    private let isCompact = false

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

#Preview("Continue Watching & Top 10") {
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
