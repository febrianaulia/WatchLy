import SwiftUI

enum WatchLyHeroRankMode {
    case weeklyTrending
    case popularMovies
    case popularSeries
}

/// The featured card plus the tinted page behind it. `header` sits between the nav and the card.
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

    private let inset: CGFloat = 34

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
            Color.clear.frame(height: WatchLyTheme.navHeight)

            header()
                .padding(.horizontal, context.metrics.sidePadding)

            if let item = currentItem {
                card(for: item)
                    .padding(.horizontal, context.metrics.sidePadding)
                    .padding(.top, 14)
            }
        }
        .background { ambient }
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

    private var ambient: some View {
        let tint = currentItem.flatMap { tints[$0.key] } ?? WatchLyTheme.canvas
        return LinearGradient(
            stops: [
                .init(color: tint, location: 0),
                .init(color: tint.opacity(0.75), location: 0.35),
                .init(color: tint.opacity(0), location: 0.92)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: currentItem?.key)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Card

    private var cardHeight: CGFloat {
        let limit = context.metrics.contentWidth * 9 / 16
        return min(limit, max(400, viewportHeight - 230))
    }

    private func card(for item: MediaItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: WatchLyRadius.hero, style: .continuous)

        return WatchLyTheme.surfaceElevated
            .overlay {
                CachedImage(
                    url: item.backdropURL ?? item.posterURL,
                    contentMode: .fill,
                    placeholder: { WatchLyTheme.surfaceElevated },
                    failure: { WatchLyTheme.surfaceElevated }
                )
                .id(item.key)
                .transition(reduceMotion ? .identity : .opacity)
            }
            .overlay { scrims }
            .overlay(alignment: .bottomLeading) {
                copy(for: item)
                    .padding(inset)
                    .id(item.key)
                    .transition(reduceMotion ? .identity : .opacity)
            }
            .overlay(alignment: .bottomTrailing) {
                chips(for: item).padding(inset)
            }
            .overlay(alignment: .topTrailing) {
                if slides.count > 1 {
                    slideControls.padding(20)
                }
            }
            .frame(height: cardHeight)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
    }

    private var copyWidth: CGFloat {
        min(537, context.metrics.contentWidth * 0.45)
    }

    // Both layers together stay above 54% black behind the copy, which keeps white text at 4.5:1 on a white frame
    private var scrims: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.78), location: 0),
                    .init(color: .black.opacity(0.58), location: 0.42),
                    .init(color: .clear, location: 0.74)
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

    private func copy(for item: MediaItem) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            WatchLyTitleLogo(
                logoURL: details[item.key]?.bestLogoURL ?? context.tmdb.cachedLogoURL(for: item),
                title: item.displayTitle,
                maxWidth: min(412, copyWidth),
                maxHeight: min(180, cardHeight * 0.27),
                alignment: .bottomLeading
            ) {
                Text(item.displayTitle)
                    .watchLyFont(size: 46, weight: .bold, relativeTo: .largeTitle)
                    .tracking(-0.8)
                    .lineLimit(2)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .frame(maxWidth: copyWidth, alignment: .leading)
            }

            facts(for: item)
                .padding(.top, 24)

            if let overview = item.overview, !overview.isEmpty {
                Text(overview)
                    .watchLyFont(size: 16.5, relativeTo: .body)
                    .lineSpacing(4)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .lineLimit(3)
                    .frame(maxWidth: copyWidth, alignment: .leading)
                    .padding(.top, 12)
            }

            actions(for: item)
                .padding(.top, 24)
        }
    }

    private func facts(for item: MediaItem) -> some View {
        let detail = details[item.key]
        let genre = detail?.genres?.first?.name ?? item.genreIds?.lazy.compactMap { context.genreNames[$0] }.first
        let values = [genre, item.year.isEmpty ? nil : item.year, detail?.lengthLabel, detail?.certification]
        return DottedList(values: values.compactMap { $0 })
            .fontWeight(.semibold)
    }

    private func actions(for item: MediaItem) -> some View {
        let isSaved = store.isSaved(item)
        let isInProgress = store.progressFor(item) != nil

        return HStack(spacing: 10) {
            WatchLyActionButton(
                title: isInProgress ? "Resume" : "Play",
                symbol: "play.fill",
                height: 42,
                cornerRadius: 21,
                fontSize: 15.5
            ) {
                context.play(item)
            }
            .accessibilityLabel("\(isInProgress ? "Resume" : "Play") \(item.displayTitle)")

            WatchLyActionButton(
                title: "More Info",
                isPrimary: false,
                height: 42,
                cornerRadius: 21,
                fontSize: 15.5
            ) {
                context.showDetails(item)
            }
            .accessibilityLabel("More info about \(item.displayTitle)")

            WatchLyCircleButton(
                symbol: isSaved ? "checkmark" : "plus",
                label: isSaved ? "Remove \(item.displayTitle) from My List" : "Add \(item.displayTitle) to My List",
                size: 42
            ) {
                store.toggleSaved(item)
            }
        }
    }

    // MARK: - Chips and Controls

    private func chips(for item: MediaItem) -> some View {
        HStack(spacing: 8) {
            if let ribbon = context.flags.ribbon(for: item) {
                chip { Text(ribbon) }
            }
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
        }
    }

    private func chip<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 7, content: content)
            .watchLyFont(size: 12.5, weight: .bold, relativeTo: .caption)
            .monospacedDigit()
            .foregroundStyle(WatchLyTheme.textPrimary)
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: WatchLyRadius.chip, style: .continuous))
    }

    private var slideControls: some View {
        HStack(spacing: 2) {
            PageDashes(count: slides.count, current: activeIndex)
                .padding(.leading, 12)
                .padding(.trailing, 6)

            slideButton("chevron.left", label: "Previous featured title") { show(activeIndex - 1) }

            if !reduceMotion {
                slideButton(
                    userPausedAutoSlide ? "play.fill" : "pause.fill",
                    label: userPausedAutoSlide ? "Resume slideshow" : "Pause slideshow"
                ) {
                    userPausedAutoSlide.toggle()
                }
            }

            slideButton("chevron.right", label: "Next featured title") { show(activeIndex + 1) }
        }
        .padding(2)
        .background(.black.opacity(0.68), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Featured title \(activeIndex + 1) of \(slides.count)")
    }

    private func slideButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: 30, height: 30)
                .contentShape(Circle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 15, hoverBrightness: -0.25))
        .accessibilityLabel(label)
        .help(label)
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
            if tints[slide.key] == nil, let artworkURL = slide.backdropURL ?? slide.posterURL {
                tints[slide.key] = await WatchLyImageCache.shared.ambientTint(for: artworkURL)
            }
            if details[slide.key] == nil {
                details[slide.key] = try? await context.tmdb.details(for: slide)
            }
        }
    }
}
