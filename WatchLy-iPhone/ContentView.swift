import SwiftUI

private enum WatchLyTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case series = "Series"
    case movies = "Movies"
    case newAndPopular = "New & Popular"
    case myList = "My List"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .series: return "tv.fill"
        case .movies: return "film.fill"
        // The tab opens on the two Top 10 lists
        case .newAndPopular: return "list.number"
        case .myList: return "bookmark.fill"
        }
    }
}

struct ContentView: View {
    @StateObject private var tmdb = TMDBService()
    @StateObject private var store = WatchLyStore()
    @StateObject private var cloudSync = WatchLyCloudSyncService()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: WatchLyTab = .home
    @State private var myListFilter: MediaKindFilter = .all

    @State private var trending: [MediaItem] = []
    @State private var popularMovies: [MediaItem] = []
    @State private var popularSeries: [MediaItem] = []
    @State private var nowPlayingMovies: [MediaItem] = []
    @State private var topRatedMovies: [MediaItem] = []
    @State private var upcomingMovies: [MediaItem] = []
    @State private var topRatedSeries: [MediaItem] = []
    @State private var onTheAirSeries: [MediaItem] = []
    @State private var indonesianMovies: [MediaItem] = []
    @State private var indonesianSeries: [MediaItem] = []
    @State private var animeMovies: [MediaItem] = []
    @State private var animeSeries: [MediaItem] = []

    // Not observed here, so a loading shelf redraws its own row and not the whole page
    @State private var shelfModel = WatchLyShelfModel()

    @State private var movieGenres: [MediaGenre] = []
    @State private var tvGenres: [MediaGenre] = []
    @State private var category: WatchLyCategoryPick?
    @State private var categoryItems: [MediaItem] = []
    @State private var categoryPage = 1
    @State private var hasMoreCategory = true
    @State private var trendingPage = 1
    @State private var canLoadMoreTrending = true

    @State private var initialLoading = false
    @State private var loadingCategory = false
    @State private var loadingMore = false
    @State private var loadMoreFailed = false
    @State private var errorMessage: String?

    @State private var isPageScrolled = false
    @State private var isSearchScrolled = false
    @State private var isSearching = false
    @State private var searchQuery = ""
    @State private var settingsPresented = false
    @State private var selectedItem: MediaItem?
    @State private var activePlayback: PlaybackTarget?

    private var isDetailPresented: Bool { selectedItem != nil }

    var body: some View {
        Group {
            if tmdb.token.isEmpty {
                WatchLyOnboardingView(tmdb: tmdb, store: store, cloudSync: cloudSync) {
                    Task { await loadAllInitialData() }
                }
            } else {
                catalogShell
            }
        }
        .background(WatchLyTheme.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {
            store.onLocalChange = {
                cloudSync.scheduleSync(tmdb: tmdb, store: store)
            }
            if cloudSync.isSignedIn {
                await cloudSync.syncAll(tmdb: tmdb, store: store)
            }
            if !tmdb.token.isEmpty {
                await loadAllInitialData()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, cloudSync.isSignedIn else { return }
            Task { await cloudSync.syncAll(tmdb: tmdb, store: store) }
        }
        // Picks up what other devices did while this one stays open
        .task(id: scenePhase == .background) {
            while scenePhase != .background && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                // Its own task, so leaving the app does not cut a sync off half way
                if cloudSync.isSignedIn { Task { await cloudSync.syncAll(tmdb: tmdb, store: store) } }
            }
        }
        .onChange(of: tmdb.token) { _, newToken in
            if !newToken.isEmpty && trending.isEmpty && !initialLoading {
                Task { await loadAllInitialData() }
            }
        }
        .sheet(isPresented: $settingsPresented) {
            WatchLySettingsView(tmdb: tmdb, store: store, cloudSync: cloudSync) {
                Task { await loadAllInitialData() }
            }
        }
        .fullScreenCover(item: $activePlayback, onDismiss: {
            WatchLyOrientationLock.lock(.portrait)
        }) { target in
            WatchLyPlayerView(
                target: target,
                savedProgress: store.progressFor(target.item)
            ) { recorded, progress, watchedSec, durationSec in
                store.recordWatch(
                    recorded,
                    progress: progress,
                    watchedSeconds: watchedSec,
                    durationSeconds: durationSec
                )
            }
        }
    }

    private func animate(_ change: () -> Void) {
        if reduceMotion {
            change()
        } else {
            withAnimation(.easeOut(duration: 0.22), change)
        }
    }

    // MARK: - Shell

    private func makeContext(width: CGFloat) -> WatchLyCatalogContext {
        WatchLyCatalogContext(
            tmdb: tmdb,
            store: store,
            metrics: WatchLyGridMetrics(width: width),
            flags: WatchLyCatalogFlags(
                topTen: Set((popularMovies.prefix(10) + popularSeries.prefix(10)).map(\.key)),
                airingThisWeek: Set(onTheAirSeries.map(\.key))
            ),
            genreNames: Dictionary(
                (movieGenres + tvGenres).map { ($0.id, $0.name) },
                uniquingKeysWith: { first, _ in first }
            ),
            play: { playDirectly($0) },
            showDetails: { item in animate { selectedItem = item } }
        )
    }

    private var catalogShell: some View {
        GeometryReader { geo in
            let context = makeContext(width: geo.size.width)
            // Below this width the five tabs no longer fit beside the logo and the icons
            let usesTabBar = geo.size.width < 760

            ZStack(alignment: .top) {
                ZStack {
                    page(context: context, viewportHeight: geo.size.height)
                        .disabled(isSearching)
                        .accessibilityElement(children: isSearching ? .ignore : .contain)
                        .accessibilityHidden(isSearching)

                    if isSearching {
                        WatchLySearchView(
                            query: $searchQuery,
                            isScrolled: $isSearchScrolled,
                            trending: trending,
                            movieGenres: movieGenres,
                            context: context,
                            onPickCategory: { pick in
                                closeSearch()
                                open(pick, in: pick == .anime ? .series : .movies)
                            }
                        )
                        .transition(reduceMotion ? .identity : .opacity)
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    TopBar(
                        selectedTab: isSearching ? nil : tab,
                        metrics: context.metrics,
                        showsTabs: !usesTabBar,
                        isSmoky: isSearching ? isSearchScrolled : isPageScrolled,
                        isSearching: isSearching,
                        query: $searchQuery,
                        onSelect: { select($0) },
                        onOpenSearch: { animate { isSearching = true } },
                        onCloseSearch: { closeSearch() },
                        onOpenSettings: { settingsPresented = true },
                        categories: { categoryMenuItems }
                    )
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if usesTabBar && !isSearching {
                        BottomTabBar(selectedTab: tab) { select($0) }
                    }
                }
                .disabled(isDetailPresented)
                .environment(\.watchLyIsInert, isDetailPresented || isSearching)
                .accessibilityHidden(isDetailPresented)

                if let item = selectedItem {
                    WatchLyDetailView(
                        item: item,
                        viewport: geo.size,
                        topInset: geo.safeAreaInsets.top,
                        context: context,
                        store: store,
                        onPlay: { target in
                            selectedItem = nil
                            activePlayback = target
                        },
                        onClose: {
                            animate { selectedItem = nil }
                        }
                    )
                    .transition(detailTransition(isCompact: context.metrics.isCompact))
                    .zIndex(60)
                }
            }
        }
        .ignoresSafeArea(.keyboard)
    }

    private func detailTransition(isCompact: Bool) -> AnyTransition {
        if reduceMotion { return .identity }
        return isCompact ? .move(edge: .bottom) : .opacity
    }

    private func page(context: WatchLyCatalogContext, viewportHeight: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .id("watchly-top")

                    if initialLoading && trending.isEmpty {
                        HomeLoadingSkeleton(
                            metrics: context.metrics,
                            heroSize: WatchLyHeroView<EmptyView>.cardSize(
                                metrics: context.metrics,
                                viewportHeight: viewportHeight
                            )
                        )
                        .padding(.top, 8)
                    } else if let errorMessage, trending.isEmpty {
                        errorState(errorMessage) { await loadAllInitialData() }
                    } else {
                        tabContent(context: context, viewportHeight: viewportHeight)
                    }
                }
                .padding(.bottom, 40)
                .scrollThresholdMarker()
            }
            .modifier(ScrollThresholdObserver(isScrolled: $isPageScrolled))
            .refreshable { await loadAllInitialData() }
            .onChange(of: tab) { _, _ in proxy.scrollTo("watchly-top", anchor: .top) }
            .onChange(of: category) { _, _ in
                proxy.scrollTo("watchly-top", anchor: .top)
                loadMoreFailed = false
            }
        }
    }

    private func select(_ target: WatchLyTab) {
        closeSearch()
        animate {
            tab = target
            category = nil
        }
    }

    private func closeSearch() {
        guard isSearching else { return }
        animate {
            isSearching = false
            searchQuery = ""
        }
        isSearchScrolled = false
    }

    // MARK: - Category Menus

    @ViewBuilder
    private var categoryMenuItems: some View {
        Section("Movies") {
            Button("Indonesian Movies") { open(.indonesian, in: .movies) }
            Button("Anime Movies") { open(.anime, in: .movies) }
            ForEach(movieGenres) { genre in
                Button(genre.name) { open(.genre(genre), in: .movies) }
            }
        }
        Section("Series") {
            Button("Indonesian Series") { open(.indonesian, in: .series) }
            Button("Anime Series") { open(.anime, in: .series) }
            ForEach(tvGenres) { genre in
                Button(genre.name) { open(.genre(genre), in: .series) }
            }
        }
    }

    private func pageTitle(_ title: String) -> some View {
        Text(title)
            .watchLyFont(size: 22, weight: .semibold, relativeTo: .title2)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }

    private func titleRow(for target: WatchLyTab) -> some View {
        let genres = target == .series ? tvGenres : movieGenres

        return HStack(spacing: 14) {
            pageTitle(target.rawValue)

            Menu {
                if category != nil {
                    Button("All \(target.rawValue)") { animate { category = nil } }
                    Divider()
                }
                Button("Indonesian") { open(.indonesian, in: target) }
                Button("Anime") { open(.anime, in: target) }
                Divider()
                ForEach(genres) { genre in
                    Button(genre.name) { open(.genre(genre), in: target) }
                }
            } label: {
                HStack(spacing: 11) {
                    Text(category?.title ?? "Genre")
                        .watchLyFont(size: 14.5, weight: .semibold, relativeTo: .subheadline)
                        .lineLimit(1)
                    MenuArrow()
                        .frame(width: MenuArrow.size.width, height: MenuArrow.size.height)
                }
                .foregroundStyle(WatchLyTheme.textPrimary)
                .padding(.horizontal, 15)
                .padding(.vertical, 6)
                .frame(minHeight: 36)
                // Translucent white, because this capsule sits on the hero tint where a fixed grey drops under 3:1
                .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                .frame(minHeight: WatchLyTheme.minTapTarget)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Genre")
            .accessibilityValue(category?.title ?? "All")

            if category != nil {
                Button {
                    animate { category = nil }
                } label: {
                    Text("Clear genre")
                        .watchLyFont(size: 14.5, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .underline()
                        .lineLimit(1)
                        .frame(minHeight: WatchLyTheme.minTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Tab Content

    @ViewBuilder
    private func tabContent(context: WatchLyCatalogContext, viewportHeight: CGFloat) -> some View {
        switch tab {
        case .home:
            homeContent(context: context, viewportHeight: viewportHeight)
        case .series, .movies:
            if let category {
                categoryContent(category, context: context)
            } else {
                libraryContent(for: tab, context: context, viewportHeight: viewportHeight)
            }
        case .newAndPopular:
            newAndPopularContent(context: context)
        case .myList:
            myListContent(context: context)
        }
    }

    private func hero(
        _ items: [MediaItem],
        rankMode: WatchLyHeroRankMode,
        context: WatchLyCatalogContext,
        viewportHeight: CGFloat,
        titleTab: WatchLyTab? = nil
    ) -> some View {
        WatchLyHeroView(
            items: items,
            context: context,
            rankMode: rankMode,
            viewportHeight: viewportHeight,
            isAutoSlidePaused: isSearching || isDetailPresented || settingsPresented || activePlayback != nil,
            store: store
        ) {
            if let titleTab { titleRow(for: titleTab) }
        }
        .id(rankMode)
    }

    private func rails<Content: View>(_ context: WatchLyCatalogContext, @ViewBuilder _ content: () -> Content) -> some View {
        LazyVStack(alignment: .leading, spacing: context.metrics.isCompact ? 20 : 26, content: content)
            .padding(.top, 26)
    }

    @ViewBuilder
    private func rail(_ title: String, _ items: [MediaItem], _ context: WatchLyCatalogContext) -> some View {
        if !items.isEmpty {
            ArtworkRail(title: title, items: items, context: context)
        }
    }

    @ViewBuilder
    private func topTen(
        _ title: String,
        _ items: [MediaItem],
        _ context: WatchLyCatalogContext,
        filled: Bool = false
    ) -> some View {
        if !items.isEmpty {
            TopTenRail(title: title, items: items, context: context, hasFilledNumerals: filled)
        }
    }

    @ViewBuilder
    private func continueWatching(_ all: [WatchProgress], _ context: WatchLyCatalogContext) -> some View {
        watching("Continue Watching", all.filter { !$0.isFinished }, context)
        watching("Watch History", all.filter(\.isFinished), context)
    }

    @ViewBuilder
    private func watching(_ title: String, _ entries: [WatchProgress], _ context: WatchLyCatalogContext) -> some View {
        if !entries.isEmpty {
            ContinueWatchingRail(
                title: title,
                entries: entries,
                context: context,
                onResume: { activePlayback = $0.playbackTarget },
                onRemove: { entry in animate { store.removeFromContinueWatching(entry) } }
            )
        }
    }

    private func homeContent(context: WatchLyCatalogContext, viewportHeight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            hero(trending, rankMode: .weeklyTrending, context: context, viewportHeight: viewportHeight)

            rails(context) {
                continueWatching(store.continueWatching, context)

                if !trending.isEmpty {
                    ArtworkRail(
                        title: "Trending Now",
                        items: trending,
                        context: context,
                        loadMoreFailed: loadMoreFailed,
                        onLoadMore: canLoadMoreTrending ? { Task { await loadMoreTrending() } } : nil
                    )
                }

                topTen("Top 10 Movies Today", popularMovies, context)
                rail("My List", store.myList, context)
                rail("Indonesian Movies", indonesianMovies, context)
                rail("Top Rated Series", topRatedSeries, context)
                topTen("Top 10 Series Today", popularSeries, context)
                rail("Anime", animeSeries, context)
                rail("Now Playing in Theaters", nowPlayingMovies, context)
                rail("Top Rated Movies", topRatedMovies, context)
                rail("Airing This Week", onTheAirSeries, contextWithoutAiringRibbon(context))
                rail("Indonesian Series", indonesianSeries, context)
                rail("Anime Movies", animeMovies, context)
                rail("Coming Soon", unreleasedMovies, context)

                ForEach(WatchLyShelf.home) { shelf in
                    ShelfRail(shelf: shelf, context: context, model: shelfModel)
                }
            }
        }
    }

    private func libraryContent(
        for target: WatchLyTab,
        context: WatchLyCatalogContext,
        viewportHeight: CGFloat
    ) -> some View {
        let isSeries = target == .series

        return VStack(alignment: .leading, spacing: 0) {
            hero(
                isSeries ? popularSeries : popularMovies,
                rankMode: isSeries ? .popularSeries : .popularMovies,
                context: context,
                viewportHeight: viewportHeight,
                titleTab: target
            )

            rails(context) {
                continueWatching(store.continueWatching.filter { $0.item.isTV == isSeries }, context)

                if isSeries {
                    rail("Airing This Week", onTheAirSeries, contextWithoutAiringRibbon(context))
                    topTen("Top 10 Series Today", popularSeries, context)
                    rail("Indonesian Series", indonesianSeries, context)
                    rail("Anime Series", animeSeries, context)
                    rail("Top Rated Series", topRatedSeries, context)
                    rail("Popular Series", Array(popularSeries.dropFirst(10)), context)
                } else {
                    rail("Now Playing in Theaters", nowPlayingMovies, context)
                    topTen("Top 10 Movies Today", popularMovies, context)
                    rail("Indonesian Movies", indonesianMovies, context)
                    rail("Anime Movies", animeMovies, context)
                    rail("Top Rated Movies", topRatedMovies, context)
                    rail("Popular Movies", Array(popularMovies.dropFirst(10)), context)
                }
            }
        }
    }

    private func newAndPopularContent(context: WatchLyCatalogContext) -> some View {
        rails(context) {
            topTen("Top 10 Movies Today", popularMovies, context, filled: true)
            topTen("Top 10 Series Today", popularSeries, context, filled: true)
            rail("Now Playing in Theaters", nowPlayingMovies, context)
            rail("Airing This Week", onTheAirSeries, contextWithoutAiringRibbon(context))
            rail("Coming Soon", unreleasedMovies, context)
        }
        .padding(.top, -12)
    }

    // TMDB's upcoming list also returns movies already out in some regions
    private var unreleasedMovies: [MediaItem] {
        upcomingMovies
            .filter { ($0.premiereDate ?? .distantPast) > .now }
            .sorted { ($0.premiereDate ?? .distantFuture) < ($1.premiereDate ?? .distantFuture) }
    }

    private func contextWithoutAiringRibbon(_ context: WatchLyCatalogContext) -> WatchLyCatalogContext {
        var copy = context
        copy.flags.airingThisWeek = []
        return copy
    }

    // MARK: - Category

    private func categoryContent(_ category: WatchLyCategoryPick, context: WatchLyCatalogContext) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            titleRow(for: tab)
                .padding(.horizontal, context.metrics.sidePadding)

            if loadingCategory {
                VStack(spacing: 14) {
                    ProgressView()
                    Text("Loading \(category.title) \(tab.rawValue.lowercased())")
                        .watchLyFont(size: 15, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 110)
            } else if let errorMessage {
                errorState(errorMessage) { await loadCategory() }
            } else if categoryItems.isEmpty {
                emptyState(
                    title: "No \(category.title) titles",
                    message: "TMDB returned nothing for this genre. Pick another one to keep browsing.",
                    actionTitle: "Show all \(tab.rawValue.lowercased())"
                ) {
                    animate { self.category = nil }
                }
            } else {
                ArtworkGrid(
                    items: categoryItems,
                    context: context,
                    loadMoreFailed: loadMoreFailed,
                    onLoadMore: hasMoreCategory ? { Task { await loadMoreCategory() } } : nil
                )
            }
        }
    }

    // MARK: - My List

    private func myListContent(context: WatchLyCatalogContext) -> some View {
        let displayed = myListFilter.apply(to: store.myList)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                pageTitle("My List")
                Spacer(minLength: 0)
                if !store.myList.isEmpty {
                    Text("\(displayed.count) \(displayed.count == 1 ? "title" : "titles")")
                        .watchLyFont(size: 14.5, relativeTo: .subheadline)
                        .monospacedDigit()
                        .foregroundStyle(WatchLyTheme.textMuted)
                }
            }
            .frame(minHeight: WatchLyTheme.minTapTarget)
            .padding(.horizontal, context.metrics.sidePadding)

            if !store.myList.isEmpty {
                HStack(spacing: 8) {
                    ForEach(MediaKindFilter.allCases) { option in
                        WatchLyFilterCapsule(title: option.rawValue, isSelected: myListFilter == option) {
                            animate { myListFilter = option }
                        }
                    }
                }
                .padding(.horizontal, context.metrics.sidePadding)
                .padding(.bottom, 6)
            }

            if store.myList.isEmpty {
                emptyState(
                    title: "Your list is empty",
                    message: "Tap + on any movie or series and it will be saved here.",
                    actionTitle: "Browse Home"
                ) {
                    select(.home)
                }
            } else if displayed.isEmpty {
                emptyState(
                    title: "No saved \(myListFilter.rawValue.lowercased())",
                    message: "Everything on your list is \(myListFilter == .movies ? "a series" : "a movie").",
                    actionTitle: "Show all"
                ) {
                    animate { myListFilter = .all }
                }
            } else {
                ArtworkGrid(items: displayed, context: context)
            }
        }
    }

    // MARK: - Empty and Error States

    private func emptyState(
        title: String,
        message: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        stateMessage(title: title, message: message) {
            WatchLyActionButton(title: actionTitle, action: action)
        }
    }

    private func errorState(_ message: String, retry: @escaping () async -> Void) -> some View {
        stateMessage(title: "The catalog did not load", message: message) {
            HStack(spacing: 10) {
                WatchLyActionButton(title: "Try Again") {
                    Task { await retry() }
                }
                WatchLyActionButton(title: "Open Settings", isPrimary: false) {
                    settingsPresented = true
                }
            }
        }
    }

    private func stateMessage<Actions: View>(
        title: String,
        message: String,
        @ViewBuilder actions: () -> Actions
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
            actions()
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 110)
    }

    // MARK: - Playback & Navigation Actions

    private func playDirectly(_ item: MediaItem) {
        if let saved = store.progressFor(item) {
            activePlayback = saved.playbackTarget
        } else {
            activePlayback = PlaybackTarget(item: item, season: 1, episode: 1, episodeTitle: nil, totalEpisodesInSeason: nil)
        }
    }

    private func open(_ pick: WatchLyCategoryPick, in target: WatchLyTab) {
        closeSearch()
        animate {
            tab = target
            category = pick
        }
        Task { await loadCategory() }
    }

    // MARK: - Async TMDB Data Loading

    @MainActor
    private func loadAllInitialData() async {
        guard !tmdb.token.isEmpty else { return }
        initialLoading = true
        errorMessage = nil
        defer { initialLoading = false }

        async let t = tmdb.list("trending/all/week")
        async let mPop = tmdb.list("movie/popular")
        async let sPop = tmdb.list("tv/popular")
        async let mNow = try? tmdb.list("movie/now_playing")
        async let mTop = try? tmdb.list("movie/top_rated")
        async let mUp = try? tmdb.list("movie/upcoming")
        async let sTop = try? tmdb.list("tv/top_rated")
        async let sAir = try? tmdb.list("tv/on_the_air")
        async let idMov = try? tmdb.indonesianMovies()
        async let idTv = try? tmdb.indonesianSeries()
        async let anMov = try? tmdb.animeMovies()
        async let anTv = try? tmdb.animeSeries()
        async let mGen = try? tmdb.genres(for: "movie")
        async let sGen = try? tmdb.genres(for: "tv")

        do {
            trending = try await t
            shelfModel.reset()
            popularMovies = try await mPop
            popularSeries = try await sPop
            nowPlayingMovies = await mNow ?? []
            topRatedMovies = await mTop ?? []
            upcomingMovies = await mUp ?? []
            topRatedSeries = await sTop ?? []
            onTheAirSeries = await sAir ?? []
            indonesianMovies = await idMov ?? []
            indonesianSeries = await idTv ?? []
            animeMovies = await anMov ?? []
            animeSeries = await anTv ?? []
            movieGenres = await mGen ?? []
            tvGenres = await sGen ?? []
            trendingPage = 1
            canLoadMoreTrending = trending.count >= 20
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadCategory() async {
        guard !tmdb.token.isEmpty, let category else { return }
        let requestedTab = tab
        loadingCategory = true
        errorMessage = nil
        loadMoreFailed = false
        categoryPage = 1

        let result: Result<[MediaItem], Error>
        do {
            result = .success(try await fetch(category, isSeries: requestedTab == .series, page: 1))
        } catch {
            result = .failure(error)
        }

        // Another genre or tab may have been picked while this one was loading
        guard self.category == category, tab == requestedTab else { return }
        loadingCategory = false
        switch result {
        case .success(let items):
            categoryItems = items
            hasMoreCategory = items.count >= 20
        case .failure(let error):
            categoryItems = []
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadMoreCategory() async {
        guard !loadingMore, hasMoreCategory, let category else { return }
        let requestedTab = tab
        loadingMore = true
        loadMoreFailed = false
        defer { loadingMore = false }

        do {
            let next = categoryPage + 1
            let items = try await fetch(category, isSeries: requestedTab == .series, page: next)
            guard self.category == category, tab == requestedTab else { return }
            categoryItems = uniqueItems(categoryItems + items)
            categoryPage = next
            hasMoreCategory = items.count >= 20
        } catch {
            loadMoreFailed = true
        }
    }

    private func fetch(_ category: WatchLyCategoryPick, isSeries: Bool, page: Int) async throws -> [MediaItem] {
        switch category {
        case .indonesian:
            return isSeries ? try await tmdb.indonesianSeries(page: page) : try await tmdb.indonesianMovies(page: page)
        case .anime:
            return isSeries ? try await tmdb.animeSeries(page: page) : try await tmdb.animeMovies(page: page)
        case .genre(let genre):
            return try await tmdb.discover(isSeries ? "tv" : "movie", genreId: genre.id, page: page)
        }
    }

    @MainActor
    private func loadMoreTrending() async {
        guard !loadingMore, canLoadMoreTrending else { return }
        loadingMore = true
        loadMoreFailed = false
        defer { loadingMore = false }

        do {
            let next = trendingPage + 1
            let nextItems = try await tmdb.list("trending/all/week", page: next)
            trending = uniqueItems(trending + nextItems)
            trendingPage = next
            canLoadMoreTrending = nextItems.count >= 20
        } catch {
            loadMoreFailed = true
        }
    }

    private func uniqueItems(_ values: [MediaItem]) -> [MediaItem] {
        var keys = Set<String>()
        return values.filter { keys.insert($0.key).inserted }
    }
}

// MARK: - Top Bar

private struct TopBar<Categories: View>: View {
    let selectedTab: WatchLyTab?
    let metrics: WatchLyGridMetrics
    let showsTabs: Bool
    let isSmoky: Bool
    let isSearching: Bool
    @Binding var query: String
    let onSelect: (WatchLyTab) -> Void
    let onOpenSearch: () -> Void
    let onCloseSearch: () -> Void
    let onOpenSettings: () -> Void
    @ViewBuilder let categories: () -> Categories

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            if isSearching {
                searchRow
            } else {
                browseRow
            }
        }
        .padding(.horizontal, metrics.sidePadding)
        .frame(height: showsTabs ? 64 : 52)
        .background { background.ignoresSafeArea(edges: .top) }
        // A bar has a fixed height; larger sizes open in the system's large content viewer instead
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var background: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.7), location: 0),
                    .init(color: .black.opacity(0.36), location: 0.6),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            SmokeBackdrop()
                .padding(.bottom, -SmokeBackdrop.drift)
                .opacity(isSmoky ? 1 : 0)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isSmoky)
    }

    // MARK: Browsing

    private var homeButton: some View {
        Button { onSelect(.home) } label: {
            WatchLyBrandLockup(iconSize: 26, fontSize: 16, showWordmark: !showsTabs || metrics.width >= 800)
                .frame(minWidth: WatchLyTheme.minTapTarget, minHeight: WatchLyTheme.minTapTarget, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle())
        .accessibilityLabel("WatchLy Home")
    }

    private var browseRow: some View {
        Group {
            homeButton
                .padding(.trailing, showsTabs ? 14 : 0)

            if showsTabs {
                HStack(spacing: 2) {
                    ForEach(WatchLyTab.allCases) { item in
                        tabButton(item)
                    }
                    Menu(content: categories) {
                        HStack(spacing: 7) {
                            Text("Categories")
                                .watchLyFont(size: 14.5, relativeTo: .subheadline)
                                .lineLimit(1)
                                .fixedSize()
                            MenuArrow()
                                .frame(width: MenuArrow.size.width, height: MenuArrow.size.height)
                        }
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .padding(.horizontal, tabPadding)
                        .frame(minHeight: WatchLyTheme.minTapTarget)
                        .contentShape(Rectangle())
                    }
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 0) {
                if !showsTabs {
                    Menu(content: categories) {
                        barIcon("line.3.horizontal.decrease")
                    }
                    .accessibilityLabel("Categories")
                }
                iconButton("magnifyingglass", label: "Search", action: onOpenSearch)
                iconButton("gearshape", label: "Settings", action: onOpenSettings)
            }
            // Lines the last glyph up with the page edge instead of its touch area
            .padding(.trailing, -11)
        }
    }

    private var tabPadding: CGFloat { metrics.width < 1000 ? 9 : 14 }

    private func tabButton(_ item: WatchLyTab) -> some View {
        let isSelected = selectedTab == item
        return Button { onSelect(item) } label: {
            // The hidden bold copy reserves the selected width, so the row does not shift on selection
            ZStack {
                Text(item.rawValue)
                    .watchLyFont(size: 14.5, weight: .bold, relativeTo: .subheadline)
                    .hidden()
                Text(item.rawValue)
                    .watchLyFont(size: 14.5, weight: isSelected ? .bold : .regular, relativeTo: .subheadline)
                    .foregroundStyle(isSelected ? WatchLyTheme.textPrimary : WatchLyTheme.textSecondary)
            }
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, tabPadding)
            .frame(minHeight: 36)
            .background(.white.opacity(isSelected ? 0.2 : 0), in: Capsule())
            .frame(minHeight: WatchLyTheme.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 18))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func barIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(WatchLyTheme.textPrimary)
            .frame(width: WatchLyTheme.minTapTarget, height: WatchLyTheme.minTapTarget)
            .contentShape(Rectangle())
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { barIcon(symbol) }
            .buttonStyle(WatchLyControlStyle(cornerRadius: 22))
            .accessibilityLabel(label)
    }

    // MARK: Searching

    private var searchRow: some View {
        HStack(spacing: 6) {
            // A phone gives the whole bar to the field
            if showsTabs {
                homeButton.padding(.trailing, 14)
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .accessibilityHidden(true)

                TextField(
                    "Search movies and series",
                    text: $query,
                    prompt: Text("Movie or series title").foregroundStyle(WatchLyTheme.textMuted)
                )
                .watchLyFont(size: 16, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isFieldFocused)

                if !query.isEmpty {
                    Button {
                        query = ""
                        isFieldFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(WatchLyTheme.textSecondary)
                            .frame(width: WatchLyTheme.minTapTarget, height: WatchLyTheme.minTapTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(WatchLyControlStyle(cornerRadius: 22))
                    .accessibilityLabel("Clear search")
                    .padding(.trailing, -10)
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 560)
            .frame(height: WatchLyTheme.minTapTarget)
            .background(.black.opacity(0.5), in: Capsule())
            .overlay(
                Capsule().strokeBorder(
                    isFieldFocused ? WatchLyTheme.focusRing : WatchLyTheme.borderInteractive,
                    lineWidth: 1
                )
            )

            Button(action: onCloseSearch) {
                Text("Cancel")
                    .watchLyFont(size: 16, weight: .medium, relativeTo: .body)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .frame(minHeight: WatchLyTheme.minTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WatchLyControlStyle())
            .keyboardShortcut(.cancelAction)
            .padding(.trailing, -8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { isFieldFocused = true }
    }
}

// MARK: - Bottom Tab Bar

/// A floating glass capsule, as in the system's own apps, so the page stays visible around and behind it.
private struct BottomTabBar: View {
    let selectedTab: WatchLyTab
    let onSelect: (WatchLyTab) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var selection

    var body: some View {
        HStack(spacing: 0) {
            ForEach(WatchLyTab.allCases) { item in
                tabButton(item)
            }
        }
        .padding(4)
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.8), value: selectedTab)
        .modifier(TabBarGlass())
        .frame(maxWidth: 520)
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
    }

    private func tabButton(_ item: WatchLyTab) -> some View {
        let isSelected = selectedTab == item
        return Button { onSelect(item) } label: {
            VStack(spacing: 3) {
                Image(systemName: item.icon)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(height: 22)
                    .accessibilityHidden(true)
                Text(item.rawValue)
                    .font(.system(size: 10, weight: isSelected ? .bold : .semibold))
                    .fixedSize()
            }
            .foregroundStyle(WatchLyTheme.textPrimary)
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.white.opacity(0.15))
                        .matchedGeometryEffect(id: "selection", in: selection)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 26))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Label(item.rawValue, systemImage: item.icon)
        }
    }
}

private struct TabBarGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            // The tint keeps white labels readable while a light poster passes behind the glass
            content.glassEffect(.regular.tint(.black.opacity(0.5)).interactive(), in: .capsule)
        } else {
            content
                .background(.black.opacity(0.5), in: Capsule())
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.5))
        }
    }
}

// MARK: - Scroll Threshold

struct ScrollThresholdObserver: ViewModifier {
    @Binding var isScrolled: Bool
    var threshold: CGFloat = 12

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > threshold
            } action: { _, scrolled in
                isScrolled = scrolled
            }
        } else {
            content
                .coordinateSpace(name: "watchly-scroll")
                .onPreferenceChange(ScrollOffsetPreferenceKey.self) { offset in
                    let scrolled = offset > threshold
                    if isScrolled != scrolled { isScrolled = scrolled }
                }
        }
    }
}

extension View {
    /// Reports the scrolled distance on iOS 17, where scroll geometry is not available.
    @ViewBuilder
    func scrollThresholdMarker() -> some View {
        if #available(iOS 18.0, *) {
            self
        } else {
            background {
                GeometryReader { geo in
                    Color.clear.preference(
                        key: ScrollOffsetPreferenceKey.self,
                        value: max(0, -geo.frame(in: .named("watchly-scroll")).minY)
                    )
                }
            }
        }
    }
}

#if DEBUG
#Preview("WatchLy iPhone") {
    ContentView()
        .preferredColorScheme(.dark)
}
#endif
