import SwiftUI

struct WatchLyDetailView: View {
    let initialItem: MediaItem
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    let onPlay: (PlaybackTarget) -> Void
    let onClose: () -> Void

    @Environment(\.openURL) private var openURL

    @State private var currentItem: MediaItem
    @State private var detail: MediaDetail?
    @State private var loadingDetail = true
    @State private var selectedSeasonNumber = 1
    @State private var episodes: [TVEpisode] = []
    @State private var loadingEpisodes = false

    @State private var synopsisExpanded = false
    @State private var showAllEpisodes = false
    @State private var showAllRelated = false
    @State private var hoveredEpisodeId: Int?

    // Authentic Netflix Modal Palette
    private let modalBg = Color(red: 0.094, green: 0.094, blue: 0.094)       // #181818
    private let cardSurface = Color(red: 0.184, green: 0.184, blue: 0.184)   // #2F2F2F
    private let selectedRowBg = Color(red: 0.200, green: 0.200, blue: 0.200) // #333333
    private let dividerColor = Color.white.opacity(0.16)
    private let labelGrey = Color(white: 0.50)

    init(
        item: MediaItem,
        tmdb: TMDBService,
        store: WatchLyStore,
        onPlay: @escaping (PlaybackTarget) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.initialItem = item
        self.tmdb = tmdb
        self.store = store
        self.onPlay = onPlay
        self.onClose = onClose
        self._currentItem = State(initialValue: item)
    }

    private var savedProgress: WatchProgress? {
        store.progressFor(currentItem)
    }

    private var primaryPlayTarget: PlaybackTarget {
        if currentItem.isTV {
            if let saved = savedProgress {
                return PlaybackTarget(
                    item: currentItem,
                    season: saved.season,
                    episode: saved.episode,
                    episodeTitle: saved.episodeTitle,
                    totalEpisodesInSeason: episodes.isEmpty ? nil : episodes.count
                )
            }
            let firstEp = episodes.first
            return PlaybackTarget(
                item: currentItem,
                season: selectedSeasonNumber,
                episode: firstEp?.episodeNumber ?? 1,
                episodeTitle: firstEp?.name,
                totalEpisodesInSeason: episodes.isEmpty ? nil : episodes.count
            )
        }
        return PlaybackTarget(
            item: currentItem,
            season: 1,
            episode: 1,
            episodeTitle: nil,
            totalEpisodesInSeason: nil
        )
    }

    var body: some View {
        GeometryReader { outerGeo in
            let isPhone = outerGeo.size.width < 600
            let modalWidth = isPhone ? outerGeo.size.width : min(max(outerGeo.size.width - 48, 320), 920)
            let isCompact = modalWidth < 640
            let hPad: CGFloat = isPhone ? 16 : (isCompact ? 22 : 42)
            let topInset = outerGeo.safeAreaInsets.top

            ZStack(alignment: .bottom) {
                // Dimmed Netflix Backdrop (tapping outside closes on iPad)
                Color.black.opacity(isPhone ? 1.0 : 0.76)
                    .ignoresSafeArea()
                    .onTapGesture {
                        if !isPhone { onClose() }
                    }

                // On iPhone: Full-Screen Edge-to-Edge Netflix Detail Sheet; On iPad: Wide Centered 920pt Modal
                ZStack(alignment: .topTrailing) {
                    modalBg

                    ScrollViewReader { scrollProxy in
                        ScrollView(showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 0) {
                                Color.clear.frame(height: 0).id("detail-top")

                                // 1. Edge-to-Edge 16:9 Netflix Hero Banner
                                heroBanner(
                                    width: modalWidth,
                                    height: isPhone
                                        ? max(240, modalWidth * 0.58) + topInset
                                        : min(max(modalWidth * 0.54, 310), 495),
                                    hPad: hPad,
                                    isPhone: isPhone,
                                    isCompact: isCompact
                                )

                                // 2. Main Modal Body Sections
                                VStack(alignment: .leading, spacing: isPhone ? 26 : 36) {
                                    // Authentic Netflix iPhone Action Stack (Full-Width White Play + Metadata + Icon Row)
                                    if isPhone {
                                        iPhoneHeaderAndActions {
                                            withAnimation(.easeInOut(duration: 0.35)) {
                                                scrollProxy.scrollTo("about-section", anchor: .top)
                                            }
                                        }
                                    } else {
                                        metadataTwoColumn(isCompact: isCompact) {
                                            withAnimation(.easeInOut(duration: 0.35)) {
                                                scrollProxy.scrollTo("about-section", anchor: .top)
                                            }
                                        }
                                    }

                                    // TV Series Episodes (Exact Netflix List Style)
                                    if currentItem.isTV {
                                        episodesSection(isCompact: isCompact, isPhone: isPhone)
                                    }

                                    // More Like This (3-Col Portrait Posters on iPhone, 3-Col Wide Cards on iPad)
                                    if let related = detail?.relatedItems, !related.isEmpty {
                                        moreLikeThisSection(related, isCompact: isCompact, isPhone: isPhone) { picked in
                                            withAnimation(.easeOut(duration: 0.22)) {
                                                currentItem = picked
                                                synopsisExpanded = false
                                                showAllEpisodes = false
                                                showAllRelated = false
                                                scrollProxy.scrollTo("detail-top", anchor: .top)
                                            }
                                        }
                                    }

                                    // Trailers & More
                                    if let trailers = detail?.youtubeTrailers, !trailers.isEmpty {
                                        trailersSection(trailers, isCompact: isCompact, isPhone: isPhone)
                                    }

                                    // Authentic Netflix "About [Title]" Footer Section
                                    aboutSection(isPhone: isPhone)
                                        .id("about-section")
                                }
                                .padding(.horizontal, hPad)
                                .padding(.top, isPhone ? 4 : 10)
                                .padding(.bottom, max(outerGeo.safeAreaInsets.bottom, 24) + 36)
                            }
                        }
                    }

                    // Liquid Glass Circular Close Button (Top-Right, zero redundant shadow pass)
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: isPhone ? 14 : 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: isPhone ? 36 : 40, height: isPhone ? 36 : 40)
                            .watchLyLiquidGlass(.controlClear, in: Circle())
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .padding(.top, isPhone ? max(topInset, 14) + 8 : 16)
                    .padding(.trailing, isPhone ? 16 : 18)
                    .accessibilityLabel("Close")
                    .keyboardShortcut(.escape, modifiers: [])
                }
                .frame(width: modalWidth)
                .frame(maxHeight: isPhone ? .infinity : max(outerGeo.size.height - 26, 420))
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: isPhone ? 0 : 14,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: isPhone ? 0 : 14,
                        style: .continuous
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: isPhone ? 0 : 14,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: isPhone ? 0 : 14,
                        style: .continuous
                    )
                    .stroke(.white.opacity(isPhone ? 0 : 0.09), lineWidth: 1)
                )
                .shadow(color: .black.opacity(isPhone ? 0 : 0.75), radius: 36, y: 12)
                .ignoresSafeArea(edges: isPhone ? .all : .bottom)
            }
        }
        .preferredColorScheme(.dark)
        .task(id: "\(currentItem.tmdbType)-\(currentItem.id)") {
            await loadFullDetail()
        }
    }

    // MARK: - 1. Edge-to-Edge Netflix 16:9 Hero Banner

    private func heroBanner(width: CGFloat, height: CGFloat, hPad: CGFloat, isPhone: Bool, isCompact: Bool) -> some View {
        let isSaved = store.isSaved(currentItem)
        let isLiked = store.isLiked(currentItem)

        return ZStack(alignment: .bottomLeading) {
            CachedImage(url: currentItem.backdropURL ?? currentItem.posterURL, contentMode: .fill) {
                LinearGradient(
                    colors: [cardSurface, modalBg],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            }
            .frame(width: width, height: height)
            .clipped()

            if !isPhone {
                LinearGradient(
                    stops: [
                        .init(color: modalBg.opacity(0.58), location: 0.0),
                        .init(color: modalBg.opacity(0.18), location: 0.45),
                        .init(color: .clear, location: 0.85)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }

            // Seamless Netflix Bottom Dissolve directly into #181818
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.42), location: 0.0),
                    .init(color: .clear, location: 0.25),
                    .init(color: modalBg.opacity(0.38), location: 0.62),
                    .init(color: modalBg.opacity(0.88), location: 0.86),
                    .init(color: modalBg, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Foreground Overlay (Logo + Actions on iPad; Clean Logo on iPhone since Play bar sits below!)
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: isPhone ? 8 : 14) {
                    WatchLyOriginalTag(label: currentItem.netflixBadgeLabel)

                    if let logoURL = detail?.bestLogoURL {
                        CachedImage(url: logoURL, contentMode: .fit) {
                            fallbackDetailTitle(isCompact: isCompact, isPhone: isPhone)
                        }
                        .frame(
                            maxWidth: isPhone ? width * 0.66 : (isCompact ? width * 0.72 : 420),
                            maxHeight: isPhone ? 68 : (isCompact ? 82 : 118),
                            alignment: .leading
                        )
                        .shadow(color: .black.opacity(0.7), radius: 12, y: 3)
                    } else {
                        fallbackDetailTitle(isCompact: isCompact, isPhone: isPhone)
                    }

                    // iPad Horizontal Action Row: [ ▶ Play ] ( + ) ( 👍 ) ( 🎬 )
                    if !isPhone {
                        HStack(spacing: 10) {
                            Button { onPlay(primaryPlayTarget) } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 17, weight: .black))
                                    Text(playButtonLabel)
                                        .font(.system(size: 16.5, weight: .bold))
                                }
                                .foregroundStyle(.black)
                                .padding(.horizontal, isCompact ? 24 : 32)
                                .frame(height: 44)
                                .background(.white, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            .buttonStyle(CinemaCardButtonStyle())
                            .watchLyHoverLift()

                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                                    store.toggleSaved(currentItem)
                                }
                            } label: {
                                netflixCircleIcon(symbol: isSaved ? "checkmark" : "plus", highlighted: isSaved)
                            }
                            .buttonStyle(CinemaCardButtonStyle())
                            .watchLyHoverLift()

                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                                    store.toggleLiked(currentItem)
                                }
                            } label: {
                                netflixCircleIcon(symbol: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup", highlighted: isLiked)
                            }
                            .buttonStyle(CinemaCardButtonStyle())
                            .watchLyHoverLift()

                            if let trailerURL = detail?.trailerURL {
                                Button { openURL(trailerURL) } label: {
                                    netflixCircleIcon(symbol: "play.tv", highlighted: false)
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .watchLyHoverLift()
                            }
                        }
                        .padding(.top, 4)
                    }
                }

                Spacer(minLength: 12)

                if !isCompact, let lang = detail?.formattedLanguage {
                    Text(lang.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.45), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.24), lineWidth: 1))
                        .padding(.bottom, 6)
                }
            }
            .padding(.horizontal, hPad)
            .padding(.bottom, isPhone ? 12 : 26)
        }
        .frame(width: width, height: height)
    }

    // MARK: - 1B. Authentic Netflix iPhone Action Bar + Metadata + Icon Row

    private func iPhoneHeaderAndActions(onTapMoreCast: @escaping () -> Void) -> some View {
        let isSaved = store.isSaved(currentItem)
        let isLiked = store.isLiked(currentItem)
        let synopsisText = (detail?.overview?.isEmpty == false ? detail?.overview : currentItem.overview)
            ?? "No description available yet."
        let isLongSynopsis = synopsisText.count > 220

        return VStack(alignment: .leading, spacing: 14) {
            // Stats Row: 95% Match · 2026 · 1 Season · HD · ★ 8.1
            HStack(spacing: 8) {
                if let match = currentItem.matchScore {
                    Text("\(match)% Match")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(WatchLyTheme.matchGreen)
                }
                if !currentItem.year.isEmpty {
                    Text(currentItem.year)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                }
                if let runtime = detail?.formattedRuntime {
                    Text(runtime)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                }
                QualityBadge(text: "4K")
                if let rating = currentItem.formattedRating {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.yellow)
                        Text(rating)
                            .font(.system(size: 13, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }

            // Iconic Netflix iPhone Full-Width Solid White Play Button
            Button { onPlay(primaryPlayTarget) } label: {
                HStack(spacing: 9) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 16, weight: .black))
                    Text(playButtonLabel)
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(.white, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(CinemaCardButtonStyle())

            // Synopsis with Read More
            VStack(alignment: .leading, spacing: 5) {
                Text(synopsisText)
                    .font(.system(size: 14, weight: .regular))
                    .lineSpacing(4)
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(synopsisExpanded ? nil : 4)
                    .fixedSize(horizontal: false, vertical: true)

                if isLongSynopsis {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) { synopsisExpanded.toggle() }
                    } label: {
                        Text(synopsisExpanded ? "Show less" : "Read more")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.60))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Compact Cast & Director line (Netflix iPhone style)
            VStack(alignment: .leading, spacing: 4) {
                if let cast = detail?.credits?.cast, !cast.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("Cast: \(cast.prefix(3).map(\.name).joined(separator: ", "))")
                            .font(.system(size: 12.5))
                            .foregroundStyle(labelGrey)
                            .lineLimit(1)
                        if cast.count > 3 {
                            Button("more", action: onTapMoreCast)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.72))
                                .buttonStyle(.plain)
                        }
                    }
                }
                if let creator = detail?.directorOrCreator {
                    Text("\(currentItem.isTV ? "Creators" : "Director"): \(creator)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(labelGrey)
                        .lineLimit(1)
                }
            }

            // Iconic Netflix iPhone Horizontal Icon Action Row: [ + My List ] [ 👍 Rate ] [ 🎬 Trailer ]
            HStack(spacing: 34) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        store.toggleSaved(currentItem)
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: isSaved ? "checkmark" : "plus")
                            .font(.system(size: 21, weight: .medium))
                            .foregroundStyle(isSaved ? WatchLyTheme.matchGreen : .white)
                            .frame(height: 24)
                        Text("My List")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        store.toggleLiked(currentItem)
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(height: 24)
                        Text(isLiked ? "Liked" : "Rate")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .buttonStyle(.plain)

                if let trailerURL = detail?.trailerURL {
                    Button { openURL(trailerURL) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: "play.tv")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(.white)
                                .frame(height: 24)
                            Text("Trailer")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func netflixCircleIcon(symbol: String, highlighted: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(highlighted ? WatchLyTheme.matchGreen : .white)
            .frame(width: 44, height: 44)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(
                Circle()
                    .stroke(.white.opacity(highlighted ? 0.85 : 0.42), lineWidth: 1.5)
            )
    }

    private var playButtonLabel: String {
        if currentItem.isTV {
            if let saved = savedProgress {
                return "Resume S\(saved.season):E\(saved.episode)"
            }
            return "Play"
        }
        return savedProgress != nil ? "Resume" : "Play"
    }

    private func fallbackDetailTitle(isCompact: Bool, isPhone: Bool) -> some View {
        Text(currentItem.displayTitle)
            .font(.system(size: isPhone ? 26 : (isCompact ? 32 : 44), weight: .bold, design: .default))
            .tracking(isPhone ? -0.6 : -1.0)
            .lineLimit(2)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.7), radius: 14, y: 3)
    }

    // MARK: - 2. Iconic Netflix Two-Column Metadata & Synopsis (iPad)

    @ViewBuilder
    private func metadataTwoColumn(isCompact: Bool, onTapMoreCast: @escaping () -> Void) -> some View {
        let synopsisText = (detail?.overview?.isEmpty == false ? detail?.overview : currentItem.overview)
            ?? "No description available yet."
        let isLongSynopsis = synopsisText.count > 260

        let leftColumn = VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let match = currentItem.matchScore {
                    Text("\(match)% Match")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(WatchLyTheme.matchGreen)
                }
                if !currentItem.year.isEmpty {
                    Text(currentItem.year)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                }
                if let runtime = detail?.formattedRuntime {
                    Text(runtime)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                }
                QualityBadge(text: "4K")
                if let rating = currentItem.formattedRating {
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.yellow)
                        Text(rating)
                            .font(.system(size: 14, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.88))
                    }
                }
            }

            HStack(spacing: 9) {
                Text(currentItem.isTV ? "TV-14" : "PG-13")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2.5)
                            .stroke(.white.opacity(0.42), lineWidth: 1)
                    )

                if let genres = detail?.genres, !genres.isEmpty {
                    Text(genres.prefix(3).map(\.name).joined(separator: ", "))
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                }
            }

            if let tagline = detail?.tagline, !tagline.isEmpty {
                Text("“\(tagline)”")
                    .font(.system(size: 14.5, weight: .medium).italic())
                    .foregroundStyle(.white.opacity(0.68))
                    .padding(.top, 2)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(synopsisText)
                    .font(.system(size: 15, weight: .regular))
                    .lineSpacing(5)
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(synopsisExpanded ? nil : 4)
                    .fixedSize(horizontal: false, vertical: true)

                if isLongSynopsis {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            synopsisExpanded.toggle()
                        }
                    } label: {
                        Text(synopsisExpanded ? "Show less" : "Read more")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.62))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }

        let rightColumn = VStack(alignment: .leading, spacing: 11) {
            if let cast = detail?.credits?.cast, !cast.isEmpty {
                let topNames = cast.prefix(3).map(\.name).joined(separator: ", ")
                VStack(alignment: .leading, spacing: 2) {
                    (
                        Text("Cast: ")
                            .foregroundStyle(labelGrey)
                        +
                        Text(topNames)
                            .foregroundStyle(.white.opacity(0.90))
                        +
                        Text(cast.count > 3 ? ", " : "")
                            .foregroundStyle(.white.opacity(0.90))
                    )
                    .font(.system(size: 13.5))
                    .lineSpacing(3.5)

                    if cast.count > 3 {
                        Button(action: onTapMoreCast) {
                            Text("more")
                                .font(.system(size: 13.5, weight: .medium).italic())
                                .foregroundStyle(.white.opacity(0.75))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let genres = detail?.genres, !genres.isEmpty {
                netflixMetaLine(label: "Genres", value: genres.map(\.name).joined(separator: ", "))
            }

            if let creator = detail?.directorOrCreator {
                netflixMetaLine(label: currentItem.isTV ? "Creators" : "Director", value: creator)
            }

            if let status = detail?.status, !status.isEmpty {
                netflixMetaLine(label: "Status", value: status)
            }
        }

        if isCompact {
            VStack(alignment: .leading, spacing: 18) {
                leftColumn
                rightColumn
            }
        } else {
            HStack(alignment: .top, spacing: 36) {
                leftColumn
                    .frame(maxWidth: .infinity, alignment: .leading)
                rightColumn
                    .frame(width: 245, alignment: .leading)
            }
        }
    }

    private func netflixMetaLine(label: String, value: String) -> some View {
        (
            Text("\(label): ")
                .foregroundStyle(labelGrey)
            +
            Text(value)
                .foregroundStyle(.white.opacity(0.90))
        )
        .font(.system(size: 13.5))
        .lineSpacing(3.5)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 3. Authentic Netflix Episodes Section

    private func episodesSection(isCompact: Bool, isPhone: Bool) -> some View {
        let seasons = detail?.regularSeasons ?? []
        let activeSeasonName = seasons.first(where: { $0.seasonNumber == selectedSeasonNumber })?.name ?? "Season \(selectedSeasonNumber)"
        let displayedEpisodes = showAllEpisodes ? episodes : Array(episodes.prefix(10))

        return VStack(alignment: .leading, spacing: 14) {
            if isPhone {
                Rectangle().fill(dividerColor).frame(height: 1)
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Episodes")
                        .font(.system(size: isPhone ? 19 : 24, weight: .bold, design: .default))
                        .tracking(-0.3)
                        .foregroundStyle(.white)

                    if !episodes.isEmpty {
                        Text("\(activeSeasonName) · \(episodes.count) Episodes")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(labelGrey)
                    }
                }

                Spacer()

                if !seasons.isEmpty {
                    Menu {
                        ForEach(seasons) { season in
                            Button {
                                selectedSeasonNumber = season.seasonNumber
                                showAllEpisodes = false
                                Task { await loadEpisodes(season: season.seasonNumber) }
                            } label: {
                                HStack {
                                    Text(season.name)
                                    if let count = season.episodeCount {
                                        Text("(\(count) Episodes)")
                                    }
                                    if season.seasonNumber == selectedSeasonNumber {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Text(activeSeasonName)
                                .font(.system(size: isPhone ? 13.5 : 15, weight: .semibold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, isPhone ? 13 : 16)
                        .frame(height: isPhone ? 36 : 40)
                        .background(Color(red: 0.14, green: 0.14, blue: 0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Color(white: 0.34), lineWidth: 1)
                        )
                    }
                }
            }

            if loadingEpisodes {
                VStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { _ in
                        ShimmerView()
                            .frame(height: isPhone ? 84 : 102)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
            } else if episodes.isEmpty {
                Text("Tap Play above to start \(activeSeasonName), Episode 1.")
                    .font(.system(size: 14))
                    .foregroundStyle(labelGrey)
                    .padding(.vertical, 8)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(displayedEpisodes.enumerated()), id: \.element.id) { idx, ep in
                        let isWatching = savedProgress?.season == ep.seasonNumber && savedProgress?.episode == ep.episodeNumber
                        let isHighlighted = isWatching || (savedProgress == nil && idx == 0) || hoveredEpisodeId == ep.id

                        netflixEpisodeRow(
                            ep: ep,
                            isHighlighted: isHighlighted,
                            watchProgress: isWatching ? (savedProgress?.progress ?? 0.2) : nil,
                            isCompact: isCompact,
                            isPhone: isPhone
                        )
                        .onHover { hovering in
                            withAnimation(.easeOut(duration: 0.15)) {
                                hoveredEpisodeId = hovering ? ep.id : (hoveredEpisodeId == ep.id ? nil : hoveredEpisodeId)
                            }
                        }

                        if idx < displayedEpisodes.count - 1 {
                            Rectangle()
                                .fill(dividerColor)
                                .frame(height: 1)
                        }
                    }
                }

                if episodes.count > 10 {
                    netflixExpandDivider(expanded: showAllEpisodes) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showAllEpisodes.toggle()
                        }
                    }
                }
            }
        }
    }

    private func netflixEpisodeRow(
        ep: TVEpisode,
        isHighlighted: Bool,
        watchProgress: Double?,
        isCompact: Bool,
        isPhone: Bool
    ) -> some View {
        Button {
            let target = PlaybackTarget(
                item: currentItem,
                season: ep.seasonNumber,
                episode: ep.episodeNumber,
                episodeTitle: ep.name,
                totalEpisodesInSeason: episodes.count
            )
            onPlay(target)
        } label: {
            if isPhone {
                // Authentic Netflix iPhone Episode Cell (Thumbnail + Title/Runtime on top, Overview underneath)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 12) {
                        ZStack {
                            CachedImage(url: ep.stillURL ?? currentItem.cardBackdropURL, contentMode: .fill) {
                                ShimmerView()
                            }
                            .frame(width: 124, height: 70)
                            .clipped()

                            Color.black.opacity(0.24)

                            Circle()
                                .fill(.black.opacity(0.58))
                                .frame(width: 34, height: 34)
                                .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.4))
                                .overlay(
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                        .offset(x: 1)
                                )

                            if let watchProgress {
                                VStack {
                                    Spacer()
                                    GeometryReader { g in
                                        ZStack(alignment: .leading) {
                                            Rectangle().fill(.white.opacity(0.28))
                                            Rectangle()
                                                .fill(WatchLyTheme.netflixRed)
                                                .frame(width: g.size.width * CGFloat(watchProgress))
                                        }
                                    }
                                    .frame(height: 3)
                                }
                            }
                        }
                        .frame(width: 124, height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(ep.episodeNumber). \(ep.name)")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)

                            if let runtime = ep.formattedRuntime {
                                Text(runtime)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(labelGrey)
                            }
                        }
                        Spacer(minLength: 4)
                    }

                    if let overview = ep.overview, !overview.isEmpty {
                        Text(overview)
                            .font(.system(size: 13))
                            .foregroundStyle(Color(white: 0.72))
                            .lineSpacing(3)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
                .padding(.vertical, 14)
                .padding(.horizontal, isHighlighted ? 8 : 0)
                .background(
                    isHighlighted ? selectedRowBg.opacity(0.65) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .contentShape(Rectangle())
            } else {
                HStack(alignment: .center, spacing: isCompact ? 12 : 18) {
                    if !isCompact {
                        Text("\(ep.episodeNumber)")
                            .font(.system(size: 22, weight: .regular, design: .default))
                            .monospacedDigit()
                            .foregroundStyle(Color(white: 0.82))
                            .frame(width: 34, alignment: .center)
                    }

                    ZStack {
                        CachedImage(url: ep.stillURL ?? currentItem.cardBackdropURL, contentMode: .fill) {
                            ShimmerView()
                        }
                        .frame(width: isCompact ? 128 : 154, height: isCompact ? 72 : 88)
                        .clipped()

                        Color.black.opacity(isHighlighted ? 0.26 : 0.18)

                        Circle()
                            .fill(.black.opacity(0.55))
                            .frame(width: 42, height: 42)
                            .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.6))
                            .overlay(
                                Image(systemName: "play.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                                    .offset(x: 1.5)
                            )
                            .opacity(isHighlighted ? 1 : 0.72)

                        if let watchProgress {
                            VStack {
                                Spacer()
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Rectangle().fill(.white.opacity(0.28))
                                        Rectangle()
                                            .fill(WatchLyTheme.netflixRed)
                                            .frame(width: g.size.width * CGFloat(watchProgress))
                                    }
                                }
                                .frame(height: 3)
                            }
                        }
                    }
                    .frame(width: isCompact ? 128 : 154, height: isCompact ? 72 : 88)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(isCompact ? "\(ep.episodeNumber). \(ep.name)" : ep.name)
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            Spacer()

                            if let runtime = ep.formattedRuntime {
                                Text(runtime)
                                    .font(.system(size: 14.5, weight: .regular))
                                    .monospacedDigit()
                                    .foregroundStyle(.white.opacity(0.84))
                            }
                        }

                        Text(ep.overview?.isEmpty == false ? ep.overview! : "Watch Episode \(ep.episodeNumber) on WatchLy.")
                            .font(.system(size: 13.5, weight: .regular))
                            .foregroundStyle(Color(white: 0.72))
                            .lineSpacing(3.5)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
                .padding(.horizontal, isCompact ? 10 : 18)
                .padding(.vertical, 18)
                .background(
                    isHighlighted ? selectedRowBg : Color.clear,
                    in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                )
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - 4. Authentic Netflix "More Like This" Grid

    private func moreLikeThisSection(_ items: [MediaItem], isCompact: Bool, isPhone: Bool, onSelect: @escaping (MediaItem) -> Void) -> some View {
        let visibleItems = showAllRelated ? Array(items.prefix(12)) : Array(items.prefix(isPhone ? 9 : 6))
        let cols = Array(
            repeating: GridItem(.flexible(), spacing: isPhone ? 10 : 16, alignment: .top),
            count: isPhone ? 3 : (isCompact ? 2 : 3)
        )

        return VStack(alignment: .leading, spacing: isPhone ? 14 : 18) {
            if isPhone {
                Rectangle().fill(dividerColor).frame(height: 1)
            }

            Text("More Like This")
                .font(.system(size: isPhone ? 19 : 24, weight: .bold, design: .default))
                .tracking(-0.3)
                .foregroundStyle(.white)

            LazyVGrid(columns: cols, spacing: isPhone ? 10 : 16) {
                ForEach(visibleItems) { related in
                    if isPhone {
                        // Crisp 3-column Netflix iPhone Poster Grid
                        Button { onSelect(related) } label: {
                            NetflixPosterCard(item: related, showTitleFooter: false)
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                    } else {
                        moreLikeThisCard(related) {
                            onSelect(related)
                        }
                    }
                }
            }

            if items.count > (isPhone ? 9 : 6) {
                netflixExpandDivider(expanded: showAllRelated) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showAllRelated.toggle()
                    }
                }
            }
        }
    }

    private func moreLikeThisCard(_ related: MediaItem, onTap: @escaping () -> Void) -> some View {
        let isSaved = store.isSaved(related)

        return VStack(alignment: .leading, spacing: 0) {
            Button(action: onTap) {
                ZStack(alignment: .bottomLeading) {
                    CachedImage(url: related.cardBackdropURL, contentMode: .fill) {
                        ShimmerView()
                    }
                    .frame(height: 142)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.32), location: 0.0),
                            .init(color: .clear, location: 0.35),
                            .init(color: .black.opacity(0.78), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    VStack {
                        HStack {
                            Image("WatchLyLogo")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 18, height: 18)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            Spacer()
                            Text(related.isTV ? "Series" : "Movie")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.88))
                                .shadow(color: .black.opacity(0.8), radius: 4)
                        }
                        .padding(10)
                        Spacer()
                    }

                    Text(related.displayTitle)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .shadow(color: .black.opacity(0.85), radius: 6, y: 1)
                        .padding(12)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let match = related.matchScore {
                            Text("\(match)% Match")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(WatchLyTheme.matchGreen)
                        }
                        HStack(spacing: 6) {
                            QualityBadge(text: "4K")
                            if !related.year.isEmpty {
                                Text(related.year)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.76))
                            }
                        }
                    }

                    Spacer()

                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
                            store.toggleSaved(related)
                        }
                    } label: {
                        Image(systemName: isSaved ? "checkmark" : "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.black.opacity(0.32), in: Circle())
                            .overlay(
                                Circle().stroke(.white.opacity(isSaved ? 0.95 : 0.55), lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                }

                Button(action: onTap) {
                    Text(related.overview?.isEmpty == false ? related.overview! : "Tap to explore this title on WatchLy.")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(Color(white: 0.80))
                        .lineSpacing(3.5)
                        .lineLimit(4)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .background(cardSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .watchLyHoverLift()
    }

    // MARK: - 5. Trailers & More Section

    private func trailersSection(_ trailers: [MediaVideo], isCompact: Bool, isPhone: Bool) -> some View {
        let cols = Array(
            repeating: GridItem(.flexible(), spacing: isPhone ? 12 : 16, alignment: .top),
            count: isPhone ? 1 : (isCompact ? 2 : 3)
        )
        return VStack(alignment: .leading, spacing: 14) {
            Text("Trailers & More")
                .font(.system(size: isPhone ? 19 : 24, weight: .bold, design: .default))
                .tracking(-0.3)
                .foregroundStyle(.white)

            LazyVGrid(columns: cols, spacing: 14) {
                ForEach(trailers.prefix(isPhone ? 2 : 3)) { video in
                    Button {
                        if let url = video.youtubeURL { openURL(url) }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            ZStack {
                                CachedImage(url: video.thumbnailURL, contentMode: .fill) {
                                    ShimmerView()
                                }
                                .frame(height: isPhone ? 185 : 132)
                                .frame(maxWidth: .infinity)
                                .clipped()

                                Color.black.opacity(0.28)

                                Circle()
                                    .fill(.black.opacity(0.60))
                                    .frame(width: 44, height: 44)
                                    .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.6))
                                    .overlay(
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(.white)
                                            .offset(x: 1.5)
                                    )
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                            Text(video.name)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(CinemaCardButtonStyle(pressedScale: 0.97))
                    .watchLyHoverLift()
                }
            }
        }
    }

    // MARK: - 6. Iconic Netflix "About [Title]" Footer

    private func aboutSection(isPhone: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Rectangle()
                .fill(dividerColor)
                .frame(height: 1)

            (
                Text("About ")
                    .font(.system(size: isPhone ? 19 : 22, weight: .regular, design: .default))
                +
                Text(currentItem.displayTitle)
                    .font(.system(size: isPhone ? 19 : 22, weight: .bold, design: .default))
            )
            .foregroundStyle(.white)
            .padding(.top, 4)

            if let cast = detail?.credits?.cast, !cast.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(cast.prefix(12)) { person in
                            VStack(spacing: 6) {
                                CachedImage(url: person.profileURL, contentMode: .fill) {
                                    ZStack {
                                        cardSurface
                                        Image(systemName: "person.fill")
                                            .font(.system(size: 18))
                                            .foregroundStyle(.white.opacity(0.32))
                                    }
                                }
                                .frame(width: isPhone ? 54 : 60, height: isPhone ? 54 : 60)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))

                                Text(person.name)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .lineLimit(1)
                            }
                            .frame(width: isPhone ? 70 : 78)
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            VStack(alignment: .leading, spacing: 8) {
                if let creator = detail?.directorOrCreator {
                    netflixMetaLine(label: currentItem.isTV ? "Creators" : "Director", value: creator)
                }
                if let cast = detail?.credits?.cast, !cast.isEmpty {
                    netflixMetaLine(label: "Cast", value: cast.prefix(12).map(\.name).joined(separator: ", "))
                }
                if let genres = detail?.genres, !genres.isEmpty {
                    netflixMetaLine(label: "Genres", value: genres.map(\.name).joined(separator: ", "))
                }
                if let language = detail?.formattedLanguage {
                    netflixMetaLine(label: "Original Language", value: language)
                }
                if let rating = currentItem.formattedRating {
                    netflixMetaLine(label: "TMDB Rating", value: "\(rating) / 10")
                }
            }
        }
    }

    // MARK: - Iconic Netflix "— ( ⌄ ) —" Expand Divider

    private func netflixExpandDivider(expanded: Bool, action: @escaping () -> Void) -> some View {
        ZStack {
            Rectangle()
                .fill(dividerColor)
                .frame(height: 1.5)

            Button(action: action) {
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color(white: 0.16), in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.55), lineWidth: 1.5))
            }
            .buttonStyle(CinemaCardButtonStyle())
            .watchLyHoverLift()
        }
        .padding(.top, 10)
    }

    // MARK: - Networking

    private func loadFullDetail() async {
        loadingDetail = true
        detail = nil
        episodes = []

        do {
            let fetched = try await tmdb.details(for: currentItem)
            detail = fetched
            loadingDetail = false

            if currentItem.isTV {
                let defaultSeason = savedProgress?.season ?? fetched.regularSeasons.first?.seasonNumber ?? 1
                selectedSeasonNumber = defaultSeason
                await loadEpisodes(season: defaultSeason)
            }
        } catch {
            loadingDetail = false
        }
    }

    private func loadEpisodes(season: Int) async {
        loadingEpisodes = true
        defer { loadingEpisodes = false }
        do {
            let seasonData = try await tmdb.seasonDetail(tvId: currentItem.id, seasonNumber: season)
            episodes = seasonData.episodes
        } catch {
            episodes = []
        }
    }
}

#if DEBUG
#Preview("Netflix Detail Modal") {
    WatchLyDetailView(
        item: MediaItem(
            id: 33238,
            title: nil,
            name: "Running Man",
            overview: "These days, as variety shows are gradually disappearing, this is one of Korea's representative variety shows that has been responsible for Sunday evenings for over 10 years.",
            posterPath: nil,
            backdropPath: nil,
            voteAverage: 8.1,
            releaseDate: nil,
            firstAirDate: "2010-07-11",
            mediaType: "tv",
            genreIds: [35],
            originalLanguage: "ko",
            popularity: 920
        ),
        tmdb: TMDBService(),
        store: WatchLyStore(),
        onPlay: { _ in },
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
#endif
