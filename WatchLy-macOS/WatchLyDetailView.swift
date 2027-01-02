import SwiftUI

/// The title window: a fixed-width sheet that scrolls as a whole over the dimmed page.
struct WatchLyDetailView: View {
    let viewport: CGSize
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

    private let inset: CGFloat = 42
    private let topMargin: CGFloat = 28
    private let collapsedEpisodes = 10
    private let collapsedRelated = 9

    init(
        item: MediaItem,
        viewport: CGSize,
        context: WatchLyCatalogContext,
        store: WatchLyStore,
        onPlay: @escaping (PlaybackTarget) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.viewport = viewport
        self.context = context
        self.store = store
        self.onPlay = onPlay
        self.onClose = onClose
        _currentItem = State(initialValue: item)
    }

    private var width: CGFloat { min(875, viewport.width - 64) }
    private var isLoading: Bool { detail == nil && detailError == nil }
    private var savedProgress: WatchProgress? { store.progressFor(currentItem) }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.7)
                .accessibilityHidden(true)

            ScrollViewReader { proxy in
                ScrollView {
                    window(proxy: proxy)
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
            }

            closeButton
                .frame(width: width, alignment: .trailing)
                .padding(.top, topMargin + 14)
        }
        .accessibilityAddTraits(.isModal)
        .task(id: currentItem.key) {
            await load()
        }
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: 34, height: 34)
                .background(WatchLyTheme.surface, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 17, hoverBrightness: 0.12))
        .keyboardShortcut(.cancelAction)
        .padding(.trailing, 14)
        .accessibilityLabel("Close")
        .help("Close (Esc)")
    }

    private func window(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            hero

            VStack(alignment: .leading, spacing: 46) {
                VStack(alignment: .leading, spacing: 24) {
                    summary(proxy: proxy)
                    if let detailError {
                        failure(detailError) { await load() }
                    }
                }

                if currentItem.isTV {
                    episodesSection
                }
                if let related = detail?.relatedItems, !related.isEmpty {
                    relatedSection(related, proxy: proxy)
                }
                if let trailers = detail?.youtubeTrailers, !trailers.isEmpty {
                    trailersSection(trailers)
                }
                if detail != nil {
                    about.id("detail-about")
                }
            }
            .padding(.horizontal, inset)
            .padding(.top, 10)
            .padding(.bottom, 46)
        }
        .frame(width: width)
        .background(WatchLyTheme.surface)
        .background(alignment: .top) {
            WatchLyStreamPreload(target: primaryTarget, savedProgress: savedProgress)
                .frame(width: 320, height: 180)
        }
        .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.chip, style: .continuous))
    }

    // MARK: - Hero

    private var hero: some View {
        let height = (width * 9 / 16).rounded()

        return WatchLyTheme.surfaceElevated
            .overlay {
                CachedImage(
                    url: currentItem.backdropURL ?? currentItem.posterURL,
                    contentMode: .fill,
                    placeholder: { WatchLyTheme.surfaceElevated },
                    failure: { WatchLyTheme.surfaceElevated }
                )
            }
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
                VStack(alignment: .leading, spacing: 20) {
                    WatchLyTitleLogo(
                        logoURL: detail?.bestLogoURL ?? context.tmdb.cachedLogoURL(for: currentItem),
                        title: currentItem.displayTitle,
                        maxWidth: width * 0.4,
                        maxHeight: 130,
                        alignment: .bottomLeading
                    ) {
                        Text(currentItem.displayTitle)
                            .watchLyFont(size: 38, weight: .bold, relativeTo: .largeTitle)
                            .tracking(-0.6)
                            .lineLimit(2)
                            .foregroundStyle(WatchLyTheme.textPrimary)
                            .frame(maxWidth: width * 0.62, alignment: .leading)
                    }

                    if let progress = savedProgress, let time = progress.timeLabel {
                        HStack(spacing: 12) {
                            WatchedBar(progress: progress.progress, height: 2, track: WatchLyTheme.textMuted)
                                .frame(width: 258)
                            Text(time)
                                .watchLyFont(size: 14, weight: .medium, relativeTo: .subheadline)
                                .monospacedDigit()
                                .foregroundStyle(WatchLyTheme.textPrimary)
                        }
                    }

                    actions
                }
                .padding(.horizontal, inset)
                .padding(.bottom, 26)
            }
            .frame(width: width, height: height)
            .clipped()
    }

    private var actions: some View {
        let isSaved = store.isSaved(currentItem)
        let isLiked = store.isLiked(currentItem)

        return HStack(spacing: 8) {
            WatchLyActionButton(title: playTitle, symbol: "play.fill", height: 36) {
                onPlay(primaryTarget)
            }

            WatchLyCircleButton(
                symbol: isSaved ? "checkmark" : "plus",
                label: isSaved ? "Remove from My List" : "Add to My List"
            ) {
                store.toggleSaved(currentItem)
            }

            WatchLyCircleButton(
                symbol: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup",
                label: isLiked ? "Remove Like" : "Like"
            ) {
                store.toggleLiked(currentItem)
            }

            if let trailerURL = detail?.trailerURL {
                WatchLyCircleButton(symbol: "film", label: "Watch the trailer on YouTube") {
                    openURL(trailerURL)
                }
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
        HStack(alignment: .top, spacing: 29) {
            VStack(alignment: .leading, spacing: 14) {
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
                .watchLyFont(size: 14, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)

                if let overview = currentItem.overview ?? detail?.overview, !overview.isEmpty {
                    Text(overview)
                        .watchLyFont(size: 14.5, relativeTo: .body)
                        .lineSpacing(5)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                } else if !isLoading {
                    Text("TMDB has no description for this title yet.")
                        .watchLyFont(size: 14.5, relativeTo: .body)
                        .foregroundStyle(WatchLyTheme.textMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 11) {
                if isLoading {
                    ForEach([220, 180, 200], id: \.self) { lineWidth in
                        ShimmerView()
                            .frame(width: lineWidth, height: 13)
                            .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.tag))
                    }
                    .accessibilityHidden(true)
                }
                if let cast = detail?.credits?.cast, !cast.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        fact("Cast", cast.prefix(3).map(\.name).joined(separator: ", "))
                        if cast.count > 3 {
                            Button {
                                scroll(to: "detail-about", proxy: proxy)
                            } label: {
                                Text("Full cast")
                                    .watchLyFont(size: 13.5, relativeTo: .footnote)
                                    .underline()
                                    .foregroundStyle(WatchLyTheme.textSecondary)
                                    .frame(minHeight: 24)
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
            .frame(width: 255, alignment: .leading)
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        Text("\(Text("\(label): ").foregroundStyle(WatchLyTheme.textMuted))\(value)")
            .watchLyFont(size: 13.5, relativeTo: .footnote)
            .lineSpacing(4)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .watchLyFont(size: 21, weight: .bold, relativeTo: .title3)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private func failure(_ message: String, retry: @escaping () async -> Void) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Some details did not load")
                    .watchLyFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                Text(message)
                    .watchLyFont(size: 13.5, relativeTo: .footnote)
                    .foregroundStyle(WatchLyTheme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            WatchLyActionButton(title: "Try Again") {
                Task { await retry() }
            }
        }
        .padding(16)
        .background(WatchLyTheme.surfaceCard, in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous))
    }

    // MARK: - Episodes

    private var seasonName: String {
        detail?.regularSeasons.first { $0.seasonNumber == season }?.name ?? "Season \(season)"
    }

    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                heading("Episodes")
                Spacer()
                seasonPicker
            }

            if isLoading || isLoadingEpisodes {
                VStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { _ in
                        ShimmerView()
                            .frame(height: 99)
                            .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.control))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Loading episodes")
            } else if let episodesError {
                failure(episodesError) { await loadEpisodes() }
            } else if episodes.isEmpty {
                Text("TMDB has no episode list for \(seasonName) yet. Play starts at Episode 1.")
                    .watchLyFont(size: 14, relativeTo: .body)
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
                HStack(spacing: 16) {
                    Text(seasonName)
                        .watchLyFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                    MenuArrow()
                        .frame(width: MenuArrow.size.width, height: MenuArrow.size.height)
                }
                .foregroundStyle(WatchLyTheme.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)
                        .strokeBorder(WatchLyTheme.borderInteractive, lineWidth: 1)
                )
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(WatchLyControlStyle())
            .fixedSize()
            .accessibilityLabel("Season")
            .accessibilityValue(seasonName)
        } else if !seasons.isEmpty {
            Text(seasonName)
                .watchLyFont(size: 15, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)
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
                        isCurrent: isInProgress || (saved == nil && index == 0)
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
                size: 40
            ) {
                animate(toggle)
            }
            .background(WatchLyTheme.surface, in: Circle())
        }
    }

    // MARK: - More Like This

    private func relatedSection(_ related: [MediaItem], proxy: ScrollViewProxy) -> some View {
        let gap: CGFloat = 17
        let cardWidth = ((width - inset * 2 - gap * 2) / 3).rounded(.down)
        let visible = Array(related.prefix(showsAllRelated ? collapsedRelated * 2 : collapsedRelated))

        return VStack(alignment: .leading, spacing: 18) {
            heading("More Like This")

            LazyVGrid(
                columns: Array(repeating: GridItem(.fixed(cardWidth), spacing: gap, alignment: .top), count: 3),
                alignment: .leading,
                spacing: 16
            ) {
                ForEach(visible, id: \.key) { item in
                    RelatedCard(item: item, width: cardWidth, tmdb: context.tmdb, store: store) {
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
        let gap: CGFloat = 17
        let cardWidth = ((width - inset * 2 - gap * 2) / 3).rounded(.down)

        return VStack(alignment: .leading, spacing: 18) {
            heading("Trailers and Clips")

            HStack(alignment: .top, spacing: gap) {
                ForEach(trailers.prefix(3)) { video in
                    if let url = video.youtubeURL {
                        TrailerCard(video: video, width: cardWidth) { openURL(url) }
                    }
                }
            }
        }
    }

    // MARK: - About

    private var about: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("About \(Text(currentItem.displayTitle).bold())")
                .watchLyFont(size: 21, relativeTo: .title3)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            if let cast = detail?.credits?.cast, !cast.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(cast.prefix(12)) { person in
                            CastPortrait(person: person)
                        }
                    }
                }
                .padding(.bottom, 4)
            }

            VStack(alignment: .leading, spacing: 9) {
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

// MARK: - Episode Row

private struct EpisodeRow: View {
    let episode: TVEpisode
    let fallbackImageURL: URL?
    let progress: Double?
    let isCurrent: Bool
    let onPlay: () -> Void

    @State private var isHovered = false

    private let thumbnailSize = CGSize(width: 137, height: 77)

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 0) {
                Text("\(episode.episodeNumber)")
                    .watchLyFont(size: 21, relativeTo: .title3)
                    .monospacedDigit()
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .frame(width: 62)

                thumbnail

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(episode.name)
                            .watchLyFont(size: 14.5, weight: .bold, relativeTo: .headline)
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
                    if let overview = episode.overview, !overview.isEmpty {
                        Text(overview)
                            .watchLyFont(size: 13, relativeTo: .footnote)
                            .lineSpacing(3)
                            .foregroundStyle(WatchLyTheme.textSecondary)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 18)
            }
            .padding(.vertical, 16)
            .frame(minHeight: 111)
            .background(
                isCurrent ? WatchLyTheme.surfaceSelected : Color.clear,
                in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle(hoverBrightness: 0))
        .onHover { isHovered = $0 }
        .accessibilityLabel(spokenLabel)
    }

    private var thumbnail: some View {
        WatchLyTheme.surfaceElevated
            .overlay {
                CachedImage(
                    url: episode.stillURL ?? fallbackImageURL,
                    contentMode: .fill,
                    placeholder: { WatchLyTheme.surfaceElevated },
                    failure: { WatchLyTheme.surfaceElevated }
                )
            }
            .overlay {
                if isHovered { PlayDisc(size: 38) }
            }
            .overlay(alignment: .bottom) {
                if let progress { WatchedBar(progress: progress) }
            }
            .frame(width: thumbnailSize.width, height: thumbnailSize.height)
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

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text(item.isTV ? "Series" : "Movie")
                        if !item.year.isEmpty { Text(item.year) }
                    }
                    .watchLyFont(size: 13.5, relativeTo: .footnote)
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .frame(height: 34)

                    // reservesSpace ignores line spacing, so a hidden six-line text sets the shared height
                    ZStack(alignment: .topLeading) {
                        Text(String(repeating: "\n", count: 5)).hidden()
                        Text(item.overview ?? "").lineLimit(6)
                    }
                    .watchLyFont(size: 12.5, relativeTo: .footnote)
                    .lineSpacing(4)
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .multilineTextAlignment(.leading)
                }
                .padding(14)
            }
            .frame(width: width, alignment: .leading)
            .background(WatchLyTheme.surfaceCard)
            .clipShape(shape)
            .contentShape(shape)
        }
        .buttonStyle(WatchLyControlStyle(hoverBrightness: 0.05))
        .accessibilityLabel(
            ["More info about \(item.displayTitle)", item.kind, item.year.isEmpty ? nil : item.year]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
        .overlay(alignment: .topTrailing) {
            WatchLyCircleButton(
                symbol: isSaved ? "checkmark" : "plus",
                label: isSaved ? "Remove \(item.displayTitle) from My List" : "Add \(item.displayTitle) to My List"
            ) {
                store.toggleSaved(item)
            }
            .padding(.top, imageHeight + 14)
            .padding(.trailing, 14)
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
                    .watchLyFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle(hoverBrightness: 0.05))
        .accessibilityLabel("Watch on YouTube: \(video.name)")
        .help("Opens YouTube in your browser")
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
                .frame(width: 62, height: 62)
                .clipShape(Circle())

            Text(person.name)
                .watchLyFont(size: 12, relativeTo: .caption)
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
