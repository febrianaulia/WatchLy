import SwiftUI

/// The title window: a fixed-width sheet over the dimmed page on a wide screen, the whole screen on a phone.
struct WatchLyDetailView: View {
    let viewport: CGSize
    let topInset: CGFloat
    let context: WatchLyCatalogContext
    @ObservedObject var store: WatchLyStore
    let onPlay: (PlaybackTarget) -> Void
    let onClose: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var currentItem: MediaItem
    @State private var detail: MediaDetail?
    @State private var detailError: String?
    @State private var season = 1
    @State private var episodes: [TVEpisode] = []
    @State private var isLoadingEpisodes = false
    @State private var episodesError: String?
    @State private var showsAllEpisodes = false
    @State private var showsAllRelated = false
    @State private var isPastHero = false

    private let topMargin: CGFloat = 28
    private let collapsedEpisodes = 10

    init(
        item: MediaItem,
        viewport: CGSize,
        topInset: CGFloat,
        context: WatchLyCatalogContext,
        store: WatchLyStore,
        onPlay: @escaping (PlaybackTarget) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.viewport = viewport
        self.topInset = topInset
        self.context = context
        self.store = store
        self.onPlay = onPlay
        self.onClose = onClose
        _currentItem = State(initialValue: item)
    }

    private var isCompact: Bool { context.metrics.isCompact }
    private var width: CGFloat { isCompact ? viewport.width : min(875, viewport.width - 64) }
    private var inset: CGFloat { isCompact ? context.metrics.sidePadding : 40 }
    private var innerWidth: CGFloat { max(0, width - inset * 2) }
    private var collapsedRelated: Int { isCompact ? 6 : 9 }
    private var compactHeroHeight: CGFloat { (width * 9 / 16).rounded() + topInset }

    private var isLoading: Bool { detail == nil && detailError == nil }
    private var savedProgress: WatchProgress? { store.progressFor(currentItem) }

    var body: some View {
        ZStack(alignment: .top) {
            (isCompact ? WatchLyTheme.surface : Color.black.opacity(0.7))
                .ignoresSafeArea()
                .accessibilityHidden(true)

            ScrollViewReader { proxy in
                ScrollView {
                    Group {
                        if isCompact {
                            page(proxy: proxy).id("detail-top")
                        } else {
                            window(proxy: proxy)
                        }
                    }
                    .scrollThresholdMarker()
                }
                .modifier(ScrollThresholdObserver(isScrolled: $isPastHero, threshold: compactHeroHeight - topInset - 48))
                .ignoresSafeArea(edges: isCompact ? .top : [])
            }

            if isCompact { pinnedTitle }

            closeButton
                .frame(width: width, alignment: .trailing)
                .padding(.top, isCompact ? 2 : topMargin + 8)
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .task(id: currentItem.key) {
            await load()
        }
    }

    // Takes over once the artwork has scrolled away, so rows never run underneath the close button
    private var pinnedTitle: some View {
        Text(currentItem.displayTitle)
            .watchLyFont(size: 17, weight: .semibold, relativeTo: .headline)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .lineLimit(1)
            .padding(.leading, inset)
            .padding(.trailing, 60)
            .frame(width: width, height: 48, alignment: .leading)
            .background { SmokeBackdrop().padding(.bottom, -SmokeBackdrop.drift).ignoresSafeArea(edges: .top) }
            .opacity(isPastHero ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isPastHero)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: 34, height: 34)
                .background(WatchLyTheme.surface, in: Circle())
                .frame(width: WatchLyTheme.minTapTarget, height: WatchLyTheme.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 22))
        .keyboardShortcut(.cancelAction)
        .padding(.trailing, 9)
        .accessibilityLabel("Close")
    }

    private func page(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            compactHero
            sections(proxy: proxy, spacing: 38)
                .padding(.top, 16)
                .padding(.bottom, 40)
        }
        .frame(width: width)
        .background(WatchLyTheme.surface)
        .background(alignment: .top) {
            WatchLyStreamPreload(target: primaryTarget, savedProgress: savedProgress)
                .frame(width: 320, height: 180)
        }
    }

    private func window(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            wideHero
            sections(proxy: proxy, spacing: 44)
                .padding(.top, 10)
                .padding(.bottom, 44)
        }
        .frame(width: width)
        .background(WatchLyTheme.surface)
        .background(alignment: .top) {
            WatchLyStreamPreload(target: primaryTarget, savedProgress: savedProgress)
                .frame(width: 320, height: 180)
        }
        .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.chip, style: .continuous))
        .padding(.vertical, topMargin)
        .frame(maxWidth: .infinity, minHeight: viewport.height, alignment: .top)
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
        }
        .id("detail-top")
    }

    private func sections(proxy: ScrollViewProxy, spacing: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            VStack(alignment: .leading, spacing: 22) {
                summary(proxy: proxy)
                if let detailError {
                    failure(detailError) { await load() }
                }
            }
            .padding(.horizontal, inset)

            if currentItem.isTV {
                episodesSection.padding(.horizontal, inset)
            }
            if let related = detail?.relatedItems, !related.isEmpty {
                relatedSection(related, proxy: proxy).padding(.horizontal, inset)
            }
            if let trailers = detail?.youtubeTrailers, !trailers.isEmpty {
                trailersSection(trailers)
            }
            if detail != nil {
                about.id("detail-about")
            }
        }
    }

    // MARK: - Hero

    private func heroArtwork(height: CGFloat) -> some View {
        WatchLyTheme.surfaceElevated
            .overlay {
                CachedImage(
                    url: currentItem.backdropURL ?? currentItem.posterURL,
                    contentMode: .fill,
                    placeholder: { WatchLyTheme.surfaceElevated },
                    failure: { WatchLyTheme.surfaceElevated }
                )
            }
            .frame(width: width, height: height)
            .clipped()
    }

    private func titleLogo(maxWidth: CGFloat, maxHeight: CGFloat, fontSize: CGFloat) -> some View {
        WatchLyTitleLogo(
            logoURL: detail?.bestLogoURL ?? context.tmdb.cachedLogoURL(for: currentItem),
            title: currentItem.displayTitle,
            maxWidth: maxWidth,
            maxHeight: maxHeight,
            alignment: .bottomLeading
        ) {
            Text(currentItem.displayTitle)
                .watchLyFont(size: fontSize, weight: .bold, relativeTo: .largeTitle)
                .tracking(-0.5)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(maxWidth: width * 0.8, alignment: .leading)
        }
    }

    private var compactHero: some View {
        VStack(alignment: .leading, spacing: 0) {
            heroArtwork(height: compactHeroHeight)
                .overlay {
                    // The top keeps the status bar readable; the bottom reaches the page color behind the title
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.55), location: 0),
                            .init(color: .black.opacity(0), location: 0.3),
                            .init(color: WatchLyTheme.surface.opacity(0.5), location: 0.62),
                            .init(color: WatchLyTheme.surface, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .bottomLeading) {
                    titleLogo(maxWidth: width * 0.62, maxHeight: 96, fontSize: 30)
                        .padding(.horizontal, inset)
                        .padding(.bottom, 6)
                }

            VStack(alignment: .leading, spacing: 16) {
                watchedTime
                WatchLyActionButton(title: playTitle, symbol: "play.fill", fillsWidth: true, height: 46, fontSize: 16.5) {
                    onPlay(primaryTarget)
                }
                labelledActions
            }
            .padding(.horizontal, inset)
            .padding(.top, 14)
        }
    }

    private var wideHero: some View {
        heroArtwork(height: (width * 9 / 16).rounded())
            .overlay {
                // At least 46% behind a large text title and 60% behind the time label, for 3:1 and 4.5:1 on a white frame
                LinearGradient(
                    stops: [
                        .init(color: WatchLyTheme.surface.opacity(0), location: 0.18),
                        .init(color: WatchLyTheme.surface.opacity(0.52), location: 0.5),
                        .init(color: WatchLyTheme.surface.opacity(0.86), location: 0.76),
                        .init(color: WatchLyTheme.surface, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 18) {
                    titleLogo(maxWidth: width * 0.4, maxHeight: 120, fontSize: 36)
                    watchedTime.frame(maxWidth: 340)
                    roundActions
                }
                .padding(.horizontal, inset)
                .padding(.bottom, 20)
            }
    }

    @ViewBuilder
    private var watchedTime: some View {
        if let progress = savedProgress, let time = progress.timeLabel {
            HStack(spacing: 12) {
                WatchedBar(progress: progress.progress, height: 3, track: WatchLyTheme.textMuted)
                Text(time)
                    .watchLyFont(size: 14, weight: .medium, relativeTo: .subheadline)
                    .monospacedDigit()
                    .foregroundStyle(WatchLyTheme.textPrimary)
            }
        }
    }

    private var roundActions: some View {
        let isSaved = store.isSaved(currentItem)
        let isLiked = store.isLiked(currentItem)

        return HStack(spacing: 6) {
            WatchLyActionButton(title: playTitle, symbol: "play.fill", height: 42) {
                onPlay(primaryTarget)
            }
            .padding(.trailing, 4)

            WatchLyCircleButton(
                symbol: isSaved ? "checkmark" : "plus",
                label: isSaved ? "Remove from My List" : "Add to My List",
                size: 40
            ) {
                store.toggleSaved(currentItem)
            }

            WatchLyCircleButton(
                symbol: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup",
                label: isLiked ? "Remove Like" : "Like",
                size: 40
            ) {
                store.toggleLiked(currentItem)
            }

            if let trailerURL = detail?.trailerURL {
                WatchLyCircleButton(symbol: "film", label: "Watch the trailer on YouTube", size: 40) {
                    openURL(trailerURL)
                }
            }
        }
    }

    // On a phone there is room for words under the icons, which a bare circle would leave to guessing
    private var labelledActions: some View {
        let isSaved = store.isSaved(currentItem)
        let isLiked = store.isLiked(currentItem)

        return HStack(alignment: .top, spacing: 14) {
            LabelledIconButton(symbol: isSaved ? "checkmark" : "plus", title: "My List") {
                store.toggleSaved(currentItem)
            }
            .accessibilityLabel(isSaved ? "Remove from My List" : "Add to My List")

            LabelledIconButton(symbol: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup", title: isLiked ? "Liked" : "Like") {
                store.toggleLiked(currentItem)
            }
            .accessibilityLabel(isLiked ? "Remove Like" : "Like")

            if let trailerURL = detail?.trailerURL {
                LabelledIconButton(symbol: "film", title: "Trailer") {
                    openURL(trailerURL)
                }
                .accessibilityLabel("Watch the trailer on YouTube")
            }
        }
    }

    private var playTitle: String {
        guard let saved = savedProgress else { return "Play" }
        return currentItem.isTV ? "Resume S\(saved.season):E\(saved.episode)" : "Resume"
    }

    private var primaryTarget: PlaybackTarget {
        let total = episodes.isEmpty ? nil : episodes.count
        guard currentItem.isTV else {
            return PlaybackTarget(item: currentItem, season: 1, episode: 1, episodeTitle: nil, totalEpisodesInSeason: nil)
        }
        if let saved = savedProgress {
            return PlaybackTarget(
                item: currentItem,
                season: saved.season,
                episode: saved.episode,
                episodeTitle: saved.episodeTitle,
                totalEpisodesInSeason: saved.season == season ? total : nil
            )
        }
        return PlaybackTarget(
            item: currentItem,
            season: season,
            episode: episodes.first?.episodeNumber ?? 1,
            episodeTitle: episodes.first?.name,
            totalEpisodesInSeason: total
        )
    }

    // MARK: - Summary

    private func summary(proxy: ScrollViewProxy) -> some View {
        let layout = isCompact
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 28))

        return layout {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 9) {
                    if !currentItem.year.isEmpty {
                        Text(currentItem.year)
                    }
                    if let length = detail?.lengthLabel {
                        Text(length)
                    }
                    if let age = detail?.certification {
                        AgeRatingBox(text: age)
                    }
                }
                .watchLyFont(size: 14.5, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)

                if let overview = currentItem.overview ?? detail?.overview, !overview.isEmpty {
                    Text(overview)
                        .watchLyFont(size: 15, relativeTo: .body)
                        .lineSpacing(4)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !isLoading {
                    Text("TMDB has no description for this title yet.")
                        .watchLyFont(size: 15, relativeTo: .body)
                        .foregroundStyle(WatchLyTheme.textMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: isCompact ? 6 : 10) {
                if isLoading {
                    ForEach([220, 180], id: \.self) { lineWidth in
                        ShimmerView()
                            .frame(width: lineWidth, height: 13)
                            .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.tag))
                    }
                    .accessibilityHidden(true)
                }
                if let cast = detail?.credits?.cast, !cast.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        fact("Cast", cast.prefix(3).map(\.name).joined(separator: ", "))
                        if cast.count > 3 {
                            Button {
                                scroll(to: "detail-about", proxy: proxy)
                            } label: {
                                Text("Full cast")
                                    .watchLyFont(size: 14, relativeTo: .footnote)
                                    .underline()
                                    .foregroundStyle(WatchLyTheme.textSecondary)
                                    .frame(minWidth: WatchLyTheme.minTapTarget, minHeight: WatchLyTheme.minTapTarget, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(WatchLyControlStyle())
                        }
                    }
                }
                if let genres = detail?.genres, !genres.isEmpty {
                    fact("Genres", genres.map(\.name).joined(separator: ", "))
                }
            }
            .frame(maxWidth: isCompact ? .infinity : 240, alignment: .leading)
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        Text("\(Text("\(label): ").foregroundStyle(WatchLyTheme.textMuted))\(value)")
            .watchLyFont(size: 14, relativeTo: .footnote)
            .lineSpacing(3)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .watchLyFont(size: context.metrics.headingSize, weight: .bold, relativeTo: .title3)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private func failure(_ message: String, retry: @escaping () async -> Void) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Some details did not load")
                    .watchLyFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                Text(message)
                    .watchLyFont(size: 14, relativeTo: .footnote)
                    .foregroundStyle(WatchLyTheme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            WatchLyActionButton(title: "Try Again") {
                Task { await retry() }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WatchLyTheme.surfaceCard, in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous))
    }

    // MARK: - Episodes

    private var seasonName: String {
        detail?.regularSeasons.first { $0.seasonNumber == season }?.name ?? "Season \(season)"
    }

    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                heading("Episodes")
                Spacer()
                seasonPicker
            }

            if isLoading || isLoadingEpisodes {
                VStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { _ in
                        ShimmerView()
                            .frame(height: 92)
                            .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.control))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Loading episodes")
            } else if let episodesError {
                failure(episodesError) { await loadEpisodes() }
            } else if episodes.isEmpty {
                Text("TMDB has no episode list for \(seasonName) yet. Play starts at Episode 1.")
                    .watchLyFont(size: 14.5, relativeTo: .body)
                    .foregroundStyle(WatchLyTheme.textMuted)
            } else {
                episodeList
            }
        }
    }

    @ViewBuilder
    private var seasonPicker: some View {
        let seasons = detail?.regularSeasons ?? []
        if seasons.count > 1 {
            Menu {
                ForEach(seasons) { option in
                    Button {
                        season = option.seasonNumber
                        showsAllEpisodes = false
                        Task { await loadEpisodes() }
                    } label: {
                        let count = option.episodeCount.map { " (\($0) episodes)" } ?? ""
                        if option.seasonNumber == season {
                            Label("\(option.name)\(count)", systemImage: "checkmark")
                        } else {
                            Text("\(option.name)\(count)")
                        }
                    }
                }
            } label: {
                HStack(spacing: 14) {
                    Text(seasonName)
                        .watchLyFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                        .lineLimit(1)
                    MenuArrow()
                        .frame(width: MenuArrow.size.width, height: MenuArrow.size.height)
                }
                .foregroundStyle(WatchLyTheme.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: WatchLyTheme.minTapTarget)
                .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)
                        .strokeBorder(WatchLyTheme.borderInteractive, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Season")
            .accessibilityValue(seasonName)
        } else if !seasons.isEmpty {
            Text(seasonName)
                .watchLyFont(size: 15, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
    }

    private var episodeList: some View {
        let saved = savedProgress
        let visible = showsAllEpisodes ? episodes : Array(episodes.prefix(collapsedEpisodes))

        return VStack(spacing: 0) {
            LazyVStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, episode in
                    let isInProgress = saved?.season == episode.seasonNumber && saved?.episode == episode.episodeNumber

                    if index > 0 { separator }
                    EpisodeRow(
                        episode: episode,
                        fallbackImageURL: currentItem.cardBackdropURL,
                        progress: isInProgress ? saved?.progress : nil,
                        isCurrent: isInProgress || (saved == nil && index == 0),
                        isCompact: isCompact
                    ) {
                        onPlay(PlaybackTarget(
                            item: currentItem,
                            season: episode.seasonNumber,
                            episode: episode.episodeNumber,
                            episodeTitle: episode.name,
                            totalEpisodesInSeason: episodes.count
                        ))
                    }
                }
            }

            if episodes.count > collapsedEpisodes {
                expandControl(isExpanded: showsAllEpisodes, subject: "episodes") {
                    showsAllEpisodes.toggle()
                }
            } else {
                separator
            }
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(WatchLyTheme.borderSubtle)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private func expandControl(isExpanded: Bool, subject: String, toggle: @escaping () -> Void) -> some View {
        ZStack {
            separator
            WatchLyCircleButton(
                symbol: isExpanded ? "chevron.up" : "chevron.down",
                label: isExpanded ? "Show fewer \(subject)" : "Show more \(subject)",
                size: 42
            ) {
                animate(toggle)
            }
            .background(WatchLyTheme.surface, in: Circle())
        }
    }

    // MARK: - More Like This

    private func relatedSection(_ related: [MediaItem], proxy: ScrollViewProxy) -> some View {
        let columns = isCompact ? 2 : 3
        let gap: CGFloat = isCompact ? 8 : 16
        let cardWidth = ((innerWidth - gap * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
        let visible = Array(related.prefix(showsAllRelated ? collapsedRelated * 2 : collapsedRelated))

        return VStack(alignment: .leading, spacing: 14) {
            heading("More Like This")

            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(cardWidth), spacing: gap, alignment: .top), count: columns),
                alignment: .leading,
                spacing: gap
            ) {
                ForEach(visible, id: \.key) { item in
                    RelatedCard(item: item, width: cardWidth, showsOverview: !isCompact, tmdb: context.tmdb, store: store) {
                        select(item, proxy: proxy)
                    }
                }
            }

            if related.count > collapsedRelated {
                expandControl(isExpanded: showsAllRelated, subject: "related titles") {
                    showsAllRelated.toggle()
                }
            }
        }
    }

    // MARK: - Trailers

    private func trailersSection(_ trailers: [MediaVideo]) -> some View {
        let gap: CGFloat = isCompact ? 8 : 16
        let cardWidth = isCompact ? 240 : ((innerWidth - gap * 2) / 3).rounded(.down)

        return VStack(alignment: .leading, spacing: 14) {
            heading("Trailers and Clips")
                .padding(.horizontal, inset)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: gap) {
                    ForEach(trailers.prefix(3)) { video in
                        if let url = video.youtubeURL {
                            TrailerCard(video: video, width: cardWidth) { openURL(url) }
                        }
                    }
                }
            }
            .contentMargins(.horizontal, inset, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }

    // MARK: - About

    private var about: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("About \(Text(currentItem.displayTitle).bold())")
                .watchLyFont(size: context.metrics.headingSize, relativeTo: .title3)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, inset)

            if let cast = detail?.credits?.cast, !cast.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 10) {
                        ForEach(cast.prefix(12)) { person in
                            CastPortrait(person: person)
                        }
                    }
                }
                .contentMargins(.horizontal, inset - 8, for: .scrollContent)
            }

            VStack(alignment: .leading, spacing: 8) {
                if let names = detail?.directorOrCreator {
                    fact(currentItem.isTV ? "Creators" : "Director", names)
                }
                if let cast = detail?.credits?.cast, !cast.isEmpty {
                    fact("Cast", cast.prefix(12).map(\.name).joined(separator: ", "))
                }
                if let writers = detail?.writers {
                    fact("Writers", writers)
                }
                if let genres = detail?.genres, !genres.isEmpty {
                    fact("Genres", genres.map(\.name).joined(separator: ", "))
                }
                if let age = detail?.certification {
                    fact("Age rating", age)
                }
                if let language = detail?.formattedLanguage {
                    fact("Original language", language)
                }
                if let status = detail?.status, !status.isEmpty {
                    fact("Status", status)
                }
                if let tagline = detail?.tagline, !tagline.isEmpty {
                    fact("Tagline", tagline)
                }
                if let rating = currentItem.formattedRating {
                    fact("TMDB rating", "\(rating) out of 10")
                }
            }
            .padding(.horizontal, inset)
        }
    }

    // MARK: - Actions

    private func animate(_ change: @escaping () -> Void) {
        if reduceMotion {
            change()
        } else {
            withAnimation(.easeOut(duration: 0.2), change)
        }
    }

    private func scroll(to id: String, proxy: ScrollViewProxy) {
        animate { proxy.scrollTo(id, anchor: .top) }
    }

    private func select(_ item: MediaItem, proxy: ScrollViewProxy) {
        proxy.scrollTo("detail-top", anchor: .top)
        showsAllEpisodes = false
        showsAllRelated = false
        currentItem = item
    }

    // MARK: - Loading

    private func load() async {
        let item = currentItem
        detail = context.tmdb.cachedDetails(for: item)
        detailError = nil
        episodes = []
        episodesError = nil

        do {
            let fetched = try await context.tmdb.details(for: item)
            guard !Task.isCancelled else { return }
            detail = fetched
            if item.isTV {
                season = savedProgress?.season ?? fetched.regularSeasons.first?.seasonNumber ?? 1
                await loadEpisodes()
            }
        } catch {
            guard !Task.isCancelled else { return }
            detailError = error.localizedDescription
        }
    }

    private func loadEpisodes() async {
        let requested = (item: currentItem, season: season)
        isLoadingEpisodes = true
        episodesError = nil

        let result: Result<[TVEpisode], Error>
        do {
            result = .success(try await context.tmdb.seasonDetail(tvId: requested.item.id, seasonNumber: requested.season).episodes)
        } catch {
            result = .failure(error)
        }

        // Another season or title may have been picked while this one was loading
        guard requested.item == currentItem, requested.season == season else { return }
        isLoadingEpisodes = false
        switch result {
        case .success(let loaded):
            episodes = loaded
        case .failure(let error):
            episodes = []
            episodesError = error.localizedDescription
        }
    }
}

// MARK: - Labelled Icon Button

private struct LabelledIconButton: View {
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 21, weight: .semibold))
                    .frame(height: 24)
                Text(title)
                    .watchLyFont(size: 12.5, weight: .medium, relativeTo: .caption)
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .lineLimit(1)
            }
            .foregroundStyle(WatchLyTheme.textPrimary)
            .frame(minWidth: 60, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle())
    }
}

// MARK: - Episode Row

private struct EpisodeRow: View {
    let episode: TVEpisode
    let fallbackImageURL: URL?
    let progress: Double?
    let isCurrent: Bool
    let isCompact: Bool
    let onPlay: () -> Void

    var body: some View {
        Button(action: onPlay) {
            Group {
                if isCompact { stackedRow } else { wideRow }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isCurrent ? WatchLyTheme.surfaceSelected : Color.clear,
                in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle())
        .accessibilityLabel(spokenLabel)
    }

    private var stackedRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                thumbnail(CGSize(width: 124, height: 70))
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(episode.episodeNumber). \(episode.name)")
                        .watchLyFont(size: 15, weight: .semibold, relativeTo: .headline)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if let runtime = episode.formattedRuntime {
                        Text(runtime)
                            .watchLyFont(size: 13.5, relativeTo: .footnote)
                            .monospacedDigit()
                            .foregroundStyle(WatchLyTheme.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            overview
        }
        .padding(.vertical, 14)
        .padding(.horizontal, isCurrent ? 10 : 0)
    }

    private var wideRow: some View {
        HStack(spacing: 0) {
            Text("\(episode.episodeNumber)")
                .watchLyFont(size: 21, relativeTo: .title3)
                .monospacedDigit()
                .foregroundStyle(WatchLyTheme.textSecondary)
                .frame(width: 58)

            thumbnail(CGSize(width: 137, height: 77))

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(episode.name)
                        .watchLyFont(size: 15, weight: .bold, relativeTo: .headline)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let runtime = episode.formattedRuntime {
                        Text(runtime)
                            .watchLyFont(size: 14, relativeTo: .subheadline)
                            .monospacedDigit()
                            .foregroundStyle(WatchLyTheme.textSecondary)
                    }
                }
                overview
            }
            .padding(.leading, 16)
            .padding(.trailing, 16)
        }
        .padding(.vertical, 16)
        .frame(minHeight: 111)
    }

    @ViewBuilder
    private var overview: some View {
        if let overview = episode.overview, !overview.isEmpty {
            Text(overview)
                .watchLyFont(size: 13.5, relativeTo: .footnote)
                .lineSpacing(2)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
    }

    private func thumbnail(_ size: CGSize) -> some View {
        WatchLyTheme.surfaceElevated
            .overlay {
                CachedImage(
                    url: episode.stillURL ?? fallbackImageURL,
                    contentMode: .fill,
                    placeholder: { WatchLyTheme.surfaceElevated },
                    failure: { WatchLyTheme.surfaceElevated }
                )
            }
            .overlay { PlayDisc(size: 32) }
            .overlay(alignment: .bottom) {
                if let progress { WatchedBar(progress: progress) }
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous))
    }

    private var spokenLabel: String {
        [
            progress == nil ? "Play episode \(episode.episodeNumber)" : "Resume episode \(episode.episodeNumber)",
            episode.name,
            episode.formattedRuntime
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}

private struct PlayDisc: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "play.fill")
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(WatchLyTheme.textPrimary)
            .offset(x: size * 0.03)
            .frame(width: size, height: size)
            .background(.black.opacity(0.6), in: Circle())
            .overlay(Circle().strokeBorder(WatchLyTheme.textPrimary, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

// MARK: - Related and Trailer Cards

private struct RelatedCard: View {
    let item: MediaItem
    let width: CGFloat
    let showsOverview: Bool
    let tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    let onSelect: () -> Void

    var body: some View {
        let imageHeight = (width * 9 / 16).rounded()
        let isSaved = store.isSaved(item)
        let shape = RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)

        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 0) {
                CardArtwork(item: item, tmdb: tmdb, size: CGSize(width: width, height: imageHeight))

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Text(item.isTV ? "Series" : "Movie")
                        if !item.year.isEmpty { Text(item.year) }
                    }
                    .watchLyFont(size: 13.5, relativeTo: .footnote)
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(minHeight: WatchLyTheme.minTapTarget)
                    // Keeps the facts clear of the button that sits over the corner of the card
                    .padding(.trailing, WatchLyTheme.minTapTarget)

                    if showsOverview {
                        // reservesSpace ignores line spacing, so a hidden six-line text sets the shared height
                        ZStack(alignment: .topLeading) {
                            Text(String(repeating: "\n", count: 5)).hidden()
                            Text(item.overview ?? "").lineLimit(6)
                        }
                        .watchLyFont(size: 13, relativeTo: .footnote)
                        .lineSpacing(3)
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .padding(.bottom, 14)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .frame(width: width, alignment: .leading)
            .background(WatchLyTheme.surfaceCard)
            .clipShape(shape)
            .contentShape(shape)
        }
        .buttonStyle(WatchLyControlStyle())
        .accessibilityLabel(
            ["More info about \(item.displayTitle)", item.kind, item.year.isEmpty ? nil : item.year]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
        .overlay(alignment: .topTrailing) {
            WatchLyCircleButton(
                symbol: isSaved ? "checkmark" : "plus",
                label: isSaved ? "Remove \(item.displayTitle) from My List" : "Add \(item.displayTitle) to My List",
                size: 34
            ) {
                store.toggleSaved(item)
            }
            .padding(.top, imageHeight + 4)
            .padding(.trailing, 4)
        }
    }
}

private struct TrailerCard: View {
    let video: MediaVideo
    let width: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9) {
                WatchLyTheme.surfaceElevated
                    .overlay {
                        CachedImage(
                            url: video.thumbnailURL,
                            contentMode: .fill,
                            placeholder: { WatchLyTheme.surfaceElevated },
                            failure: { WatchLyTheme.surfaceElevated }
                        )
                    }
                    .overlay { PlayDisc(size: 44) }
                    .frame(width: width, height: (width * 9 / 16).rounded())
                    .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous))

                Text(video.name)
                    .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle())
        .accessibilityLabel("Watch on YouTube: \(video.name)")
    }
}

private struct CastPortrait: View {
    let person: CastMember

    var body: some View {
        VStack(spacing: 7) {
            WatchLyTheme.surfaceCard
                .overlay {
                    CachedImage(
                        url: person.profileURL,
                        contentMode: .fill,
                        placeholder: { initials },
                        failure: { initials }
                    )
                }
                .frame(width: 64, height: 64)
                .clipShape(Circle())

            Text(person.name)
                .font(.system(size: 12.5))
                .foregroundStyle(WatchLyTheme.textSecondary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(width: 82)
        // The cast line below reads the same names out as one sentence
        .accessibilityHidden(true)
    }

    private var initials: some View {
        Text(person.name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined())
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(WatchLyTheme.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchLyTheme.surfaceCard)
    }
}
