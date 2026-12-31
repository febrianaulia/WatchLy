import SwiftUI

enum WatchLyHeroRankMode {
    case weeklyTrending
    case popularMovies
    case popularSeries
}

/// The featured card plus the tinted page behind it. `header` sits between the top bar and the card.
struct WatchLyHeroView<Header: View>: View {
    let items: [MediaItem]
    let context: WatchLyCatalogContext
    let rankMode: WatchLyHeroRankMode
    let viewportHeight: CGFloat
    let isAutoSlidePaused: Bool
    @ObservedObject var store: WatchLyStore
    @ViewBuilder let header: () -> Header

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeIndex = 0
    @State private var userPausedAutoSlide = false
    @State private var details: [String: MediaDetail] = [:]
    @State private var tints: [String: Color] = [:]
    @State private var resolvedKeys: Set<String> = []

    /// Portrait on a phone, where the artwork is a poster; landscape everywhere else.
    static func cardSize(metrics: WatchLyGridMetrics, viewportHeight: CGFloat) -> CGSize {
        let width = metrics.contentWidth
        let height = metrics.isCompact
            ? min(width * 1.42, max(400, viewportHeight * 0.66))
            : min(width * 9 / 16, max(400, viewportHeight - 230))
        return CGSize(width: width, height: height.rounded())
    }

    private var isCompact: Bool { context.metrics.isCompact }
    private var inset: CGFloat { isCompact ? 16 : 32 }

    private var slides: [MediaItem] {
        let withArtwork = items.filter { $0.backdropPath != nil }
        return Array((withArtwork.isEmpty ? items : withArtwork).prefix(5))
    }

    private var currentItem: MediaItem? {
        slides.isEmpty ? nil : slides[min(activeIndex, slides.count - 1)]
    }

    private var isSlideshowPaused: Bool {
        isAutoSlidePaused || userPausedAutoSlide || reduceMotion
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header()
                .padding(.horizontal, context.metrics.sidePadding)

            if let item = currentItem {
                card(for: item)
                    .padding(.horizontal, context.metrics.sidePadding)
                    .padding(.top, 8)
            }
        }
        .background { ambient }
        // The card has a fixed size, so its text stops growing before it would cover the artwork
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .task(id: slides.map(\.key)) {
            if activeIndex >= slides.count { activeIndex = 0 }
            await loadSlides()
        }
        .task(id: "\(slides.count)-\(activeIndex)-\(isSlideshowPaused)") {
            guard slides.count > 1, !isSlideshowPaused else { return }
            try? await Task.sleep(for: .seconds(9))
            guard !Task.isCancelled else { return }
            show(activeIndex + 1)
        }
    }

    // Reaches far above the card, so the tint also fills the status bar and the pull-to-refresh gap
    private var ambient: some View {
        let tint = currentItem.flatMap { tints[$0.key] } ?? WatchLyTheme.canvas
        let overscroll: CGFloat = 700

        return VStack(spacing: 0) {
            tint.frame(height: overscroll)
            LinearGradient(
                stops: [
                    .init(color: tint, location: 0),
                    .init(color: tint.opacity(0.75), location: 0.35),
                    .init(color: tint.opacity(0), location: 0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .padding(.top, -overscroll)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: currentItem?.key)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Card

    private func artworkURL(for item: MediaItem) -> URL? {
        guard isCompact else { return item.backdropURL ?? item.posterURL }
        return details[item.key]?.images?.textlessPosterURL ?? item.backdropURL ?? item.posterURL
    }

    private func card(for item: MediaItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: WatchLyRadius.hero, style: .continuous)
        let size = Self.cardSize(metrics: context.metrics, viewportHeight: viewportHeight)

        return WatchLyTheme.surfaceElevated
            .overlay {
                // A phone waits for the details request, which decides between the poster and the backdrop
                if !isCompact || resolvedKeys.contains(item.key) {
                    CachedImage(
                        url: artworkURL(for: item),
                        contentMode: .fill,
                        placeholder: { WatchLyTheme.surfaceElevated },
                        failure: { WatchLyTheme.surfaceElevated }
                    )
                    .id(item.key)
                    .transition(reduceMotion ? .identity : .opacity)
                }
            }
            .overlay { scrims }
            .overlay(alignment: isCompact ? .bottom : .bottomLeading) {
                Group {
                    if isCompact {
                        portraitCopy(for: item, width: size.width - inset * 2)
                    } else {
                        landscapeCopy(for: item, cardHeight: size.height)
                    }
                }
                .padding(inset)
                .id(item.key)
                .transition(reduceMotion ? .identity : .opacity)
            }
            .overlay(alignment: isCompact ? .topLeading : .bottomTrailing) {
                chips(for: item).padding(isCompact ? 12 : inset)
            }
            .overlay(alignment: .topTrailing) {
                if slides.count > 1 {
                    slideControls.padding(isCompact ? 12 : 20)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
            .contentShape(shape)
            .simultaneousGesture(swipe)
    }

    // At least 54% black behind every line of text, which keeps white text at 4.5:1 on a white frame
    @ViewBuilder
    private var scrims: some View {
        if isCompact {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.34),
                    .init(color: .black.opacity(0.56), location: 0.58),
                    .init(color: .black.opacity(0.82), location: 0.78),
                    .init(color: .black.opacity(0.92), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        } else {
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.78), location: 0),
                        .init(color: .black.opacity(0.58), location: 0.46),
                        .init(color: .clear, location: 0.78)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.35),
                        .init(color: .black.opacity(0.62), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .allowsHitTesting(false)
        }
    }

    private func portraitCopy(for item: MediaItem, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            logo(for: item, maxWidth: min(280, width * 0.82), maxHeight: 112, fontSize: 34, alignment: .bottom)
            facts(for: item, size: 14)
                .padding(.top, 14)
            actions(for: item, fillsWidth: true)
                .padding(.top, 16)
        }
        .frame(maxWidth: .infinity)
    }

    private func landscapeCopy(for item: MediaItem, cardHeight: CGFloat) -> some View {
        let width = min(500, context.metrics.contentWidth * 0.46)

        return VStack(alignment: .leading, spacing: 0) {
            logo(
                for: item,
                maxWidth: min(400, width),
                maxHeight: min(160, cardHeight * 0.26),
                fontSize: 42,
                alignment: .bottomLeading
            )
            facts(for: item, size: 14.5)
                .padding(.top, 20)

            if let overview = item.overview, !overview.isEmpty {
                Text(overview)
                    .watchLyFont(size: 16, relativeTo: .body)
                    .lineSpacing(3)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .lineLimit(3)
                    .frame(maxWidth: width, alignment: .leading)
                    .padding(.top, 10)
            }

            actions(for: item, fillsWidth: false)
                .padding(.top, 20)
        }
    }

    private func logo(
        for item: MediaItem,
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        fontSize: CGFloat,
        alignment: Alignment
    ) -> some View {
        WatchLyTitleLogo(
            logoURL: details[item.key]?.bestLogoURL ?? context.tmdb.cachedLogoURL(for: item),
            title: item.displayTitle,
            maxWidth: maxWidth,
            maxHeight: maxHeight,
            alignment: alignment
        ) {
            Text(item.displayTitle)
                .watchLyFont(size: fontSize, weight: .bold, relativeTo: .largeTitle)
                .tracking(-0.6)
                .multilineTextAlignment(isCompact ? .center : .leading)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(maxWidth: isCompact ? .infinity : maxWidth, alignment: isCompact ? .center : .leading)
        }
    }

    private func facts(for item: MediaItem, size: CGFloat) -> some View {
        let detail = details[item.key]
        let genre = detail?.genres?.first?.name ?? item.genreIds?.lazy.compactMap { context.genreNames[$0] }.first
        let values = [genre, item.year.isEmpty ? nil : item.year, detail?.lengthLabel, detail?.certification]
        return DottedList(values: values.compactMap { $0 }, size: size)
            .fontWeight(.semibold)
    }

    private func actions(for item: MediaItem, fillsWidth: Bool) -> some View {
        let isSaved = store.isSaved(item)
        let isInProgress = store.progressFor(item) != nil
        let height: CGFloat = 44

        return HStack(spacing: 10) {
            WatchLyActionButton(
                title: isInProgress ? "Resume" : "Play",
                symbol: "play.fill",
                fillsWidth: fillsWidth,
                height: height,
                cornerRadius: height / 2
            ) {
                context.play(item)
            }
            .accessibilityLabel("\(isInProgress ? "Resume" : "Play") \(item.displayTitle)")

            WatchLyActionButton(
                title: "More Info",
                isPrimary: false,
                fillsWidth: fillsWidth,
                height: height,
                cornerRadius: height / 2
            ) {
                context.showDetails(item)
            }
            .accessibilityLabel("More info about \(item.displayTitle)")

            WatchLyCircleButton(
                symbol: isSaved ? "checkmark" : "plus",
                label: isSaved ? "Remove \(item.displayTitle) from My List" : "Add \(item.displayTitle) to My List",
                size: height
            ) {
                store.toggleSaved(item)
            }
        }
    }

    // MARK: - Chips and Controls

    private func chips(for item: MediaItem) -> some View {
        HStack(spacing: 8) {
            if let rank = items.firstIndex(of: item).map({ $0 + 1 }) {
                chip {
                    switch rankMode {
                    case .weeklyTrending:
                        Text("No. \(rank) Trending This Week")
                    case .popularMovies:
                        TopTenBadge(scale: 0.8)
                        Text("Movies No. \(rank)")
                    case .popularSeries:
                        TopTenBadge(scale: 0.8)
                        Text("Series No. \(rank)")
                    }
                }
            }
            // A second chip would cover the face on most portrait posters
            if !isCompact, let ribbon = context.flags.ribbon(for: item) {
                chip { Text(ribbon) }
            }
        }
    }

    private func chip<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 7, content: content)
            .font(.system(size: 12.5, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(WatchLyTheme.textPrimary)
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: WatchLyRadius.chip, style: .continuous))
    }

    private var slideControls: some View {
        HStack(spacing: 0) {
            PageDashes(count: slides.count, current: activeIndex)
                .padding(.leading, 14)
                .padding(.trailing, isCompact && reduceMotion ? 14 : 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Featured title")
                .accessibilityValue("\(activeIndex + 1) of \(slides.count)")
                .accessibilityAdjustableAction { direction in
                    show(direction == .increment ? activeIndex + 1 : activeIndex - 1)
                }

            // A phone swipes between slides; the buttons would crowd its narrow card
            if !isCompact {
                slideButton("chevron.left", label: "Previous featured title") { show(activeIndex - 1) }
            }
            if !reduceMotion {
                slideButton(
                    userPausedAutoSlide ? "play.fill" : "pause.fill",
                    label: userPausedAutoSlide ? "Resume slideshow" : "Pause slideshow"
                ) {
                    userPausedAutoSlide.toggle()
                }
            }
            if !isCompact {
                slideButton("chevron.right", label: "Next featured title") { show(activeIndex + 1) }
            }
        }
        .frame(minHeight: 30)
        .background(.black.opacity(0.68), in: Capsule())
    }

    private func slideButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: WatchLyTheme.minTapTarget, height: 30)
                // The capsule stays slim while the touch area keeps its 44 points
                .padding(.vertical, 7)
                .contentShape(Rectangle())
                .padding(.vertical, -7)
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 15))
        .accessibilityLabel(label)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let dx = value.translation.width
                guard slides.count > 1, abs(dx) > 48, abs(dx) > abs(value.translation.height) * 2 else { return }
                show(dx < 0 ? activeIndex + 1 : activeIndex - 1)
            }
    }

    // MARK: - Slides

    private func show(_ index: Int) {
        guard !slides.isEmpty else { return }
        let next = (index + slides.count) % slides.count
        if reduceMotion {
            activeIndex = next
        } else {
            withAnimation(.easeInOut(duration: 0.35)) {
                activeIndex = next
            }
        }
    }

    private func loadSlides() async {
        for slide in slides {
            if details[slide.key] == nil {
                details[slide.key] = try? await context.tmdb.details(for: slide)
            }
            guard !Task.isCancelled else { return }
            resolvedKeys.insert(slide.key)
            if tints[slide.key] == nil, let url = artworkURL(for: slide) {
                tints[slide.key] = await WatchLyImageCache.shared.ambientTint(for: url)
            }
        }
    }
}
