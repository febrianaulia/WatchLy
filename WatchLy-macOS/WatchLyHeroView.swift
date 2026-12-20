import SwiftUI

struct WatchLyHeroView: View {
    let items: [MediaItem]
    let genres: [MediaGenre]
    let viewportSize: CGSize
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    let isAutoSlidePaused: Bool
    let onPlay: (MediaItem) -> Void
    let onMoreInfo: (MediaItem) -> Void

    @State private var activeIndex = 0
    @State private var logoURLs: [Int: URL] = [:]

    private var isPhoneLayout: Bool {
        viewportSize.width < 600
    }

    private var slides: [MediaItem] {
        let withArtwork = items.filter { isPhoneLayout ? ($0.posterPath != nil || $0.backdropPath != nil) : $0.backdropPath != nil }
        let source = withArtwork.isEmpty ? items : withArtwork
        return Array(source.prefix(5))
    }

    private var currentItem: MediaItem? {
        guard !slides.isEmpty else { return nil }
        return slides[min(activeIndex, slides.count - 1)]
    }

    var body: some View {
        GeometryReader { geo in
            let isPhone = geo.size.width < 600
            let isCompact = geo.size.width < 700
            let heroHeight = geo.size.height

            ZStack(alignment: isPhone ? .bottom : .bottomLeading) {
                // Full-bleed Artwork (Portrait Poster on iPhone for crisp framing, 16:9 Backdrop on iPad)
                Group {
                    if let item = currentItem {
                        let heroImageURL = isPhone ? (item.posterURL ?? item.backdropURL) : item.backdropURL
                        CachedImage(url: heroImageURL, contentMode: .fill) {
                            LinearGradient(
                                colors: [Color(red: 0.12, green: 0.10, blue: 0.18), WatchLyTheme.canvas],
                                startPoint: .topTrailing,
                                endPoint: .bottomLeading
                            )
                        }
                        .id("hero-bg-\(item.id)-\(isPhone)")
                        .transition(.opacity)
                    } else {
                        ShimmerView()
                    }
                }
                .frame(width: geo.size.width, height: heroHeight, alignment: .top)
                .clipped()
                .animation(.easeInOut(duration: 0.65), value: currentItem?.id)

                // Subtle Top Edge Blend beneath the 52pt Smoke Header Bar
                LinearGradient(
                    stops: [
                        .init(color: WatchLyTheme.canvas.opacity(0.45), location: 0.0),
                        .init(color: WatchLyTheme.canvas.opacity(0.14), location: 0.14),
                        .init(color: .clear, location: 0.28)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Left Side Dramatic Vignette for iPad Left-Aligned Typography
                if !isPhone {
                    LinearGradient(
                        stops: [
                            .init(color: WatchLyTheme.canvas.opacity(0.88), location: 0.0),
                            .init(color: WatchLyTheme.canvas.opacity(0.54), location: 0.34),
                            .init(color: WatchLyTheme.canvas.opacity(0.12), location: 0.62),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }

                // Seamless Bottom Fade into Canvas (Zero Hard Seam!)
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: isPhone ? 0.36 : 0.38),
                        .init(color: WatchLyTheme.canvas.opacity(0.68), location: isPhone ? 0.68 : 0.72),
                        .init(color: WatchLyTheme.canvas.opacity(0.95), location: 0.90),
                        .init(color: WatchLyTheme.canvas, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Hero Foreground Content Stack
                if let item = currentItem {
                    if isPhone {
                        iPhoneHeroStack(for: item, width: geo.size.width)
                    } else {
                        iPadHeroStack(for: item, width: geo.size.width, isCompact: isCompact)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if isPhone, let item = currentItem {
                    onMoreInfo(item)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 36)
                    .onEnded { value in
                        guard slides.count > 1 else { return }
                        if value.translation.width < -40 {
                            advanceSlide(by: 1)
                        } else if value.translation.width > 40 {
                            advanceSlide(by: -1)
                        }
                    }
            )
        }
        .frame(height: heroViewportHeight)
        .task(id: slides.map(\.id)) {
            if activeIndex >= slides.count { activeIndex = 0 }
            await preloadLogos()
        }
        .task(id: "\(slides.count)-\(isAutoSlidePaused)") {
            guard slides.count > 1, !isAutoSlidePaused else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(9))
                guard !Task.isCancelled else { break }
                await MainActor.run {
                    advanceSlide(by: 1)
                }
            }
        }
    }

    private var heroViewportHeight: CGFloat {
        if isPhoneLayout {
            return min(max(viewportSize.height * 0.64, 470), 580)
        }
        let isLandscape = viewportSize.width > viewportSize.height
        return isLandscape
            ? min(max(viewportSize.height * 0.62, 460), 600)
            : min(max(viewportSize.height * 0.54, 460), 580)
    }

    // MARK: - Authentic Netflix iPhone Centered Hero Layout

    private func iPhoneHeroStack(for item: MediaItem, width: CGFloat) -> some View {
        let itemGenres = resolveGenres(for: item)
        let isSaved = store.isSaved(item)
        let savedProgress = store.progressFor(item)

        return VStack(spacing: 10) {
            WatchLyOriginalTag(label: item.netflixBadgeLabel)

            // Centered Official TMDB Title Logo or Bold SF Pro Display Title
            if let logoURL = logoURLs[item.id] {
                CachedImage(url: logoURL, contentMode: .fit) {
                    Text(item.displayTitle)
                        .font(.system(size: 32, weight: .bold, design: .default))
                        .tracking(-0.8)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: width * 0.74, maxHeight: 84, alignment: .center)
                .shadow(color: .black.opacity(0.75), radius: 12, y: 3)
            } else {
                Text(item.displayTitle)
                    .font(.system(size: 32, weight: .bold, design: .default))
                    .tracking(-0.8)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.75), radius: 14, y: 3)
                    .padding(.horizontal, 12)
            }

            // Centered Top 10 Rank + Genres Line
            HStack(spacing: 8) {
                NetflixTop10Badge(compact: true)
                Text("#\(min(activeIndex + 1, 10)) in \(item.isTV ? "Series" : "Movies") Today")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
            }

            HStack(spacing: 6) {
                if let match = item.matchScore {
                    Text("\(match)% Match")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(WatchLyTheme.matchGreen)
                }
                if !itemGenres.isEmpty {
                    Text("•")
                        .foregroundStyle(.white.opacity(0.45))
                    Text(itemGenres.prefix(3).joined(separator: " • "))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(1)
                } else if !item.year.isEmpty {
                    Text("• \(item.year)")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.82))
                }
            }

            // Iconic Netflix iPhone Full-Width Equal Dual CTA Buttons: [ ▶ Play ] [ + My List ]
            HStack(spacing: 10) {
                Button { onPlay(item) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 15, weight: .black))
                        Text(savedProgress != nil ? "Resume" : "Play")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(.white, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(CinemaCardButtonStyle())

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        store.toggleSaved(item)
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: isSaved ? "checkmark" : "plus")
                            .font(.system(size: 15, weight: .bold))
                        Text(isSaved ? "My List" : "My List")
                            .font(.system(size: 15.5, weight: .semibold))
                    }
                    .foregroundStyle(isSaved ? WatchLyTheme.matchGreen : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(isSaved ? WatchLyTheme.matchGreen.opacity(0.55) : .white.opacity(0.24), lineWidth: 1)
                    )
                }
                .buttonStyle(CinemaCardButtonStyle())
            }
            .padding(.top, 4)

            // Centered Slide Indicator Dots + Subtle Info Hint
            if slides.count > 1 {
                HStack(spacing: 6) {
                    ForEach(Array(slides.enumerated()), id: \.element.id) { idx, _ in
                        Capsule()
                            .fill(idx == activeIndex ? WatchLyTheme.netflixRed : .white.opacity(0.32))
                            .frame(width: idx == activeIndex ? 20 : 6, height: 3.5)
                    }
                }
                .padding(.top, 4)
            }
        }
        .id("hero-phone-\(item.id)")
        .transition(.opacity)
        .animation(.easeOut(duration: 0.4), value: item.id)
        .padding(.horizontal, 18)
        .padding(.bottom, 16)
    }

    // MARK: - iPad Cinematic Left-Aligned Hero Layout

    private func iPadHeroStack(for item: MediaItem, width: CGFloat, isCompact: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 24) {
            VStack(alignment: .leading, spacing: isCompact ? 12 : 16) {
                WatchLyOriginalTag(label: item.netflixBadgeLabel)

                titleGraphic(for: item, width: width, isCompact: isCompact)

                HStack(spacing: 10) {
                    NetflixTop10Badge()
                    Text("#\(min(activeIndex + 1, 10)) in \(item.isTV ? "Series" : "Movies") Today")
                        .font(.system(size: isCompact ? 13 : 15, weight: .bold))
                        .foregroundStyle(.white)
                }

                metadataBar(for: item, isCompact: isCompact)

                if let overview = item.overview, !overview.isEmpty {
                    Text(overview)
                        .font(.system(size: isCompact ? 13.5 : 15, weight: .regular))
                        .lineSpacing(4.5)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(isCompact ? 2 : 3)
                        .frame(maxWidth: isCompact ? width - 56 : 560, alignment: .leading)
                        .shadow(color: .black.opacity(0.55), radius: 8, y: 2)
                }

                actionButtons(for: item, isCompact: isCompact)
                    .padding(.top, 4)
            }
            .id("hero-content-\(item.id)")
            .transition(.opacity.combined(with: .offset(y: 6)))
            .animation(.easeOut(duration: 0.45), value: item.id)

            Spacer(minLength: 12)

            if slides.count > 1 && !isCompact {
                carouselControls
            }
        }
        .padding(.horizontal, isCompact ? 22 : max(36, width * 0.045))
        .padding(.bottom, isCompact ? 26 : 38)
    }

    @ViewBuilder
    private func titleGraphic(for item: MediaItem, width: CGFloat, isCompact: Bool) -> some View {
        if let logoURL = logoURLs[item.id] {
            CachedImage(url: logoURL, contentMode: .fit) {
                fallbackTitle(item.displayTitle, width: width, isCompact: isCompact)
            }
            .frame(maxWidth: isCompact ? width * 0.72 : 460, maxHeight: isCompact ? 96 : 132, alignment: .leading)
            .shadow(color: .black.opacity(0.65), radius: 14, y: 4)
        } else {
            fallbackTitle(item.displayTitle, width: width, isCompact: isCompact)
        }
    }

    private func fallbackTitle(_ title: String, width: CGFloat, isCompact: Bool) -> some View {
        Text(title)
            .font(.system(size: isCompact ? 36 : min(width * 0.056, 60), weight: .bold, design: .default))
            .tracking(-1.2)
            .lineSpacing(-3)
            .lineLimit(2)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.65), radius: 16, y: 4)
            .frame(maxWidth: isCompact ? width - 48 : 660, alignment: .leading)
    }

    private func metadataBar(for item: MediaItem, isCompact: Bool) -> some View {
        let itemGenres = resolveGenres(for: item)
        return HStack(spacing: 10) {
            if let match = item.matchScore {
                Text("\(match)% Match")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(WatchLyTheme.matchGreen)
            }
            if !item.year.isEmpty {
                Text(item.year)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.84))
            }
            QualityBadge(text: "4K")
            if let rating = item.formattedRating {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.yellow)
                    Text(rating)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            if !isCompact && !itemGenres.isEmpty {
                Text("•")
                    .foregroundStyle(.white.opacity(0.4))
                Text(itemGenres.prefix(3).joined(separator: " • "))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.74))
                    .lineLimit(1)
            }
        }
    }

    private func actionButtons(for item: MediaItem, isCompact: Bool) -> some View {
        let isSaved = store.isSaved(item)
        let savedProgress = store.progressFor(item)

        return HStack(spacing: 12) {
            Button { onPlay(item) } label: {
                HStack(spacing: 9) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 16, weight: .black))
                    Text(savedProgress != nil ? "Resume" : "Play")
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, isCompact ? 24 : 30)
                .frame(height: 48)
                .background(.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
            }
            .buttonStyle(CinemaCardButtonStyle())
            .watchLyHoverLift()

            Button { onMoreInfo(item) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 17, weight: .semibold))
                    Text("More Info")
                        .font(.system(size: 15.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, isCompact ? 18 : 24)
                .frame(height: 48)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(.white.opacity(0.24), lineWidth: 1)
                )
            }
            .buttonStyle(CinemaCardButtonStyle())
            .watchLyHoverLift()

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                    store.toggleSaved(item)
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: isSaved ? "checkmark" : "plus")
                        .font(.system(size: 16, weight: .bold))
                    if !isCompact {
                        Text(isSaved ? "In My List" : "My List")
                            .font(.system(size: 14.5, weight: .semibold))
                    }
                }
                .foregroundStyle(isSaved ? WatchLyTheme.matchGreen : .white)
                .padding(.horizontal, isCompact ? 15 : 18)
                .frame(height: 48)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(isSaved ? WatchLyTheme.matchGreen.opacity(0.55) : .white.opacity(0.24), lineWidth: 1)
                )
            }
            .buttonStyle(CinemaCardButtonStyle())
            .watchLyHoverLift()
            .accessibilityLabel(isSaved ? "Remove from My List" : "Add to My List")
        }
    }

    private var carouselControls: some View {
        VStack(alignment: .trailing, spacing: 14) {
            HStack(spacing: 8) {
                Button { advanceSlide(by: -1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 1))
                }
                .buttonStyle(CinemaCardButtonStyle())

                Button { advanceSlide(by: 1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 1))
                }
                .buttonStyle(CinemaCardButtonStyle())
            }

            HStack(spacing: 6) {
                ForEach(Array(slides.enumerated()), id: \.element.id) { idx, _ in
                    Button {
                        withAnimation(.easeInOut(duration: 0.45)) { activeIndex = idx }
                    } label: {
                        Capsule()
                            .fill(idx == activeIndex ? WatchLyTheme.netflixRed : .white.opacity(0.32))
                            .frame(width: idx == activeIndex ? 26 : 9, height: 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, 6)
    }

    private func advanceSlide(by delta: Int) {
        guard !slides.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.5)) {
            activeIndex = (activeIndex + delta + slides.count) % slides.count
        }
    }

    private func resolveGenres(for item: MediaItem) -> [String] {
        guard let ids = item.genreIds, !ids.isEmpty else { return [] }
        let lookup = Dictionary(uniqueKeysWithValues: genres.map { ($0.id, $0.name) })
        return ids.compactMap { lookup[$0] }
    }

    private func preloadLogos() async {
        for slide in slides {
            if logoURLs[slide.id] != nil { continue }
            if let url = await tmdb.logoURL(for: slide) {
                await MainActor.run {
                    withAnimation(.easeOut(duration: 0.3)) {
                        logoURLs[slide.id] = url
                    }
                }
            }
        }
    }
}
