import SwiftUI

private enum WatchLyTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case series = "Series"
    case movies = "Movies"
    case newAndPopular = "New & Popular"
    case myList = "My List"

    var id: String { rawValue }
}

struct ContentView: View {
    @StateObject private var tmdb = TMDBService()
    @ObservedObject var store: WatchLyStore
    @ObservedObject var cloudSync: WatchLyCloudSyncService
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
    @State private var isWindowFullScreen = false
    @State private var isSearching = false
    @State private var searchQuery = ""
    @State private var settingsPresented = false
    @State private var selectedItem: MediaItem?
    @State private var activePlayback: PlaybackTarget?
    @State private var preview = CardPreviewModel()

    private var isOverlayPresented: Bool {
        selectedItem != nil || activePlayback != nil
    }

    var body: some View {
        ZStack {
            WatchLyMacWindowConfigurator { fullScreen in
                isWindowFullScreen = fullScreen
            }
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)

            if tmdb.token.isEmpty {
                WatchLyOnboardingView(tmdb: tmdb, store: store, cloudSync: cloudSync) {
                    Task { await loadAllInitialData() }
                }
            } else {
                catalogShell
            }

            if let target = activePlayback {
                WatchLyPlayerView(
                    target: target,
                    savedProgress: store.progressFor(target.item),
                    isFullScreen: isWindowFullScreen,
                    onProgressUpdate: { recorded, progress, watchedSec, durationSec in
                        store.recordWatch(
                            recorded,
                            progress: progress,
                            watchedSeconds: watchedSec,
                            durationSeconds: durationSec
                        )
                    },
                    onClose: {
                        animate { activePlayback = nil }
                    }
                )
                .transition(reduceMotion ? .identity : .opacity)
                .zIndex(80)
            }
        }
        .background(WatchLyTheme.canvas.ignoresSafeArea())
        // Scrolling pages draw under the title bar unless something solid covers it
        .overlay(alignment: .top) {
            if !isWindowFullScreen {
                WatchLyTheme.titleBar
                    .ignoresSafeArea(edges: .top)
                    .frame(height: 0)
                    .allowsHitTesting(false)
            }
        }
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
        // The Mac does not always report a switch between apps through the scene phase
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard cloudSync.isSignedIn else { return }
            Task { await cloudSync.syncAll(tmdb: tmdb, store: store) }
        }
        .onChange(of: tmdb.token) { _, newToken in
            if !newToken.isEmpty && trending.isEmpty && !initialLoading {
                Task { await loadAllInitialData() }
            }
        }
        .onChange(of: isOverlayPresented) { _, _ in preview.dismiss() }
        .sheet(isPresented: $settingsPresented) {
            WatchLySettingsView(tmdb: tmdb, store: store, cloudSync: cloudSync) {
                Task { await loadAllInitialData() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlyOpenSettings)) { _ in
            settingsPresented = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlyOpenSearch)) { _ in
            guard !tmdb.token.isEmpty, activePlayback == nil else { return }
            selectedItem = nil
            openSearch()
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlyRefreshCatalog)) { _ in
            guard !tmdb.token.isEmpty else { return }
            Task { await loadAllInitialData() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlySelectTab)) { note in
            guard !tmdb.token.isEmpty, activePlayback == nil,
                  let raw = note.object as? String,
                  let target = WatchLyTab(rawValue: raw) else { return }
            selectedItem = nil
            select(target)
        }
    }

    private func animate(_ change: () -> Void) {
        if reduceMotion {
            change()
        } else {
            withAnimation(.easeOut(duration: 0.2), change)
        }
    }

    // MARK: - Shell

    private func makeContext(width: CGFloat) -> WatchLyCatalogContext {
        WatchLyCatalogContext(
            tmdb: tmdb,
            store: store,
            preview: preview,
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

            ZStack(alignment: .top) {
                Group {
                    page(context: context, viewport: geo.size)
                        .disabled(isSearching)
                        // Hiding alone leaves the scroll view's children readable, so they are collapsed first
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

                    TopNavBar(
                        selectedTab: isSearching ? nil : tab,
                        metrics: context.metrics,
                        isSmoky: isSearching ? isSearchScrolled : isPageScrolled,
                        isSearching: isSearching,
                        respondsToEscape: !isOverlayPresented,
                        query: $searchQuery,
                        onSelect: { select($0) },
                        onOpenSearch: { openSearch() },
                        onCloseSearch: { closeSearch() },
                        onOpenSettings: { settingsPresented = true },
                        categories: { categoryMenuItems }
                    )

                    CardPreviewLayer(
                        model: preview,
                        context: context,
                        onResume: { activePlayback = $0.playbackTarget },
                        onRemove: { entry in animate { store.removeFromContinueWatching(entry) } }
                    )
                }
                .disabled(isOverlayPresented)
                .environment(\.watchLyIsInert, isOverlayPresented || isSearching)
                .accessibilityHidden(isOverlayPresented)

                if let item = selectedItem {
                    WatchLyDetailView(
                        item: item,
                        viewport: geo.size,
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
                    .transition(reduceMotion ? .identity : .opacity)
                    .zIndex(60)
                }
            }
            .coordinateSpace(name: WatchLyCatalogContext.shellSpace)
            .onContinuousHover(coordinateSpace: .named(WatchLyCatalogContext.shellSpace)) { phase in
                if case .active(let point) = phase {
                    preview.pointerMoved(to: point)
                } else {
                    preview.pointerMoved(to: nil)
                }
            }
            .onChange(of: geo.size, initial: true) { _, size in
                let side = context.metrics.sidePadding - 2
                preview.bounds = CGRect(
                    x: side,
                    y: WatchLyTheme.navHeight,
                    width: size.width - side * 2,
                    height: size.height - WatchLyTheme.navHeight - 12
                )
            }
        }
    }

    private func page(context: WatchLyCatalogContext, viewport: CGSize) -> some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .id("watchly-top")

                    if initialLoading && trending.isEmpty {
                        HomeLoadingSkeleton(metrics: context.metrics, heroHeight: max(400, viewport.height - 230))
                    } else if let errorMessage, trending.isEmpty {
                        errorState(errorMessage) { await loadAllInitialData() }
                            .padding(.top, WatchLyTheme.navHeight)
                    } else {
                        tabContent(context: context, viewportHeight: viewport.height)
                    }
                }
                .padding(.bottom, 64)
                .scrollThresholdMarker()
            }
            .modifier(ScrollThresholdObserver(isScrolled: $isPageScrolled))
            .onChange(of: tab) { _, _ in proxy.scrollTo("watchly-top", anchor: .top) }
            .onChange(of: category) { _, _ in
                proxy.scrollTo("watchly-top", anchor: .top)
                loadMoreFailed = false
            }
        }
    }

    private func select(_ target: WatchLyTab) {
        closeSearch()
        preview.dismiss()
        animate {
            tab = target
            category = nil
        }
    }

    private func openSearch() {
        preview.dismiss()
        animate { isSearching = true }
    }

    private func closeSearch() {
        guard isSearching else { return }
        preview.dismiss()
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

    private func titleRow(for target: WatchLyTab) -> some View {
        let genres = target == .series ? tvGenres : movieGenres

        return HStack(spacing: 15) {
            Text(target.rawValue)
                .watchLyFont(size: 21, weight: .semibold, relativeTo: .title2)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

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
                HStack(spacing: 13) {
                    Text(category?.title ?? "Genre")
                        .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                    MenuArrow()
                        .frame(width: MenuArrow.size.width, height: MenuArrow.size.height)
                }
                .foregroundStyle(WatchLyTheme.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                // Translucent white, because this capsule sits on the hero tint where a fixed grey drops under 3:1
                .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                .contentShape(Capsule())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(WatchLyControlStyle(cornerRadius: 17))
            .fixedSize()
            .accessibilityLabel("Genre")
            .accessibilityValue(category?.title ?? "All")

            if category != nil {
                Button {
                    animate { category = nil }
                } label: {
                    Text("Clear genre")
                        .watchLyFont(size: 14, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .underline()
                        .frame(height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 11)
        .padding(.bottom, 6)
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
            isAutoSlidePaused: isSearching || isOverlayPresented || settingsPresented,
            store: store
        ) {
            if let titleTab { titleRow(for: titleTab) }
        }
        .id(rankMode)
    }

    private func rails<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        LazyVStack(alignment: .leading, spacing: 26, content: content)
            .padding(.top, 34)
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

            rails {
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

            rails {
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
        rails {
            topTen("Top 10 Movies Today", popularMovies, context, filled: true)
            topTen("Top 10 Series Today", popularSeries, context, filled: true)
            rail("Now Playing in Theaters", nowPlayingMovies, context)
            rail("Airing This Week", onTheAirSeries, contextWithoutAiringRibbon(context))
            rail("Coming Soon", unreleasedMovies, context)
        }
        .padding(.top, WatchLyTheme.navHeight)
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
        VStack(alignment: .leading, spacing: 16) {
            titleRow(for: tab)
                .padding(.horizontal, context.metrics.sidePadding)

            if loadingCategory {
                VStack(spacing: 14) {
                    ProgressView()
                    Text("Loading \(category.title) \(tab.rawValue.lowercased())")
                        .watchLyFont(size: 14, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 120)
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
        .padding(.top, WatchLyTheme.navHeight)
    }

    // MARK: - My List

    private func myListContent(context: WatchLyCatalogContext) -> some View {
        let displayed = myListFilter.apply(to: store.myList)

        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 15) {
                Text("My List")
                    .watchLyFont(size: 21, weight: .semibold, relativeTo: .title2)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                if !store.myList.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(MediaKindFilter.allCases) { option in
                            WatchLyFilterCapsule(title: option.rawValue, isSelected: myListFilter == option) {
                                animate { myListFilter = option }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Text("\(displayed.count) \(displayed.count == 1 ? "title" : "titles")")
                        .watchLyFont(size: 14, relativeTo: .subheadline)
                        .monospacedDigit()
                        .foregroundStyle(WatchLyTheme.textMuted)
                }
            }
            .frame(minHeight: 34)
            .padding(.top, 11)
            .padding(.bottom, 6)
            .padding(.horizontal, context.metrics.sidePadding)

            if store.myList.isEmpty {
                emptyState(
                    title: "Your list is empty",
                    message: "Press + on any movie or series and it will be saved here.",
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
        .padding(.top, WatchLyTheme.navHeight)
    }

    // MARK: - Empty and Error States

    private func emptyState(
        title: String,
        message: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .watchLyFont(size: 24, weight: .semibold, relativeTo: .title2)
                .foregroundStyle(WatchLyTheme.textPrimary)
            Text(message)
                .watchLyFont(size: 15, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            WatchLyActionButton(title: actionTitle, height: 40, action: action)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 130)
    }

    private func errorState(_ message: String, retry: @escaping () async -> Void) -> some View {
        VStack(spacing: 10) {
            Text("The catalog did not load")
                .watchLyFont(size: 24, weight: .semibold, relativeTo: .title2)
                .foregroundStyle(WatchLyTheme.textPrimary)
            Text(message)
                .watchLyFont(size: 15, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            HStack(spacing: 10) {
                WatchLyActionButton(title: "Try Again", height: 40) {
                    Task { await retry() }
                }
                WatchLyActionButton(title: "Open Settings", isPrimary: false, height: 40) {
                    settingsPresented = true
                }
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 130)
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
        preview.dismiss()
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

// MARK: - Top Navigation

private struct TopNavBar<Categories: View>: View {
    let selectedTab: WatchLyTab?
    let metrics: WatchLyGridMetrics
    let isSmoky: Bool
    let isSearching: Bool
    let respondsToEscape: Bool
    @Binding var query: String
    let onSelect: (WatchLyTab) -> Void
    let onOpenSearch: () -> Void
    let onCloseSearch: () -> Void
    let onOpenSettings: () -> Void
    @ViewBuilder let categories: () -> Categories

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFieldFocused: Bool

    // Tighter tabs leave room for the open search field at the minimum window width
    private var tabPadding: CGFloat { metrics.width < 1080 ? 9 : 14 }

    var body: some View {
        HStack(spacing: 0) {
            Button { onSelect(.home) } label: {
                WatchLyBrandLockup(iconSize: 26, fontSize: 15.5)
                    .frame(height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(WatchLyControlStyle())
            .accessibilityLabel("WatchLy Home")
            .padding(.trailing, 18)

            HStack(spacing: 2) {
                ForEach(WatchLyTab.allCases) { item in
                    tabButton(item)
                }
                categoriesMenu
            }

            Spacer(minLength: 16)

            if isSearching {
                searchField
            } else {
                iconButton("magnifyingglass", size: 19, label: "Search", hint: "Search (⌘F)", action: onOpenSearch)
            }

            iconButton("gearshape", size: 19, label: "Settings", hint: "Settings (⌘,)", action: onOpenSettings)
                .padding(.leading, 10)
        }
        .padding(.horizontal, metrics.sidePadding)
        .frame(height: WatchLyTheme.navHeight)
        .background { background }
    }

    private var background: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.78), location: 0),
                    .init(color: .black.opacity(0.42), location: 0.55),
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

    private func tabButton(_ item: WatchLyTab) -> some View {
        let isSelected = selectedTab == item
        return Button { onSelect(item) } label: {
            // The hidden bold copy reserves the selected width, so the row does not shift on selection
            ZStack {
                Text(item.rawValue)
                    .watchLyFont(size: 14, weight: .bold, relativeTo: .subheadline)
                    .hidden()
                Text(item.rawValue)
                    .watchLyFont(size: 14, weight: isSelected ? .bold : .regular, relativeTo: .subheadline)
                    .foregroundStyle(isSelected ? WatchLyTheme.textPrimary : WatchLyTheme.textSecondary)
            }
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, tabPadding)
            .frame(height: 36)
            .background(.white.opacity(isSelected ? 0.2 : 0), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 18, hoverBrightness: 0.2))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var categoriesMenu: some View {
        Menu {
            categories()
        } label: {
            HStack(spacing: 7) {
                Text("Categories")
                    .watchLyFont(size: 14, relativeTo: .subheadline)
                MenuArrow()
                    .frame(width: MenuArrow.size.width, height: MenuArrow.size.height)
            }
            .foregroundStyle(WatchLyTheme.textSecondary)
            .padding(.horizontal, tabPadding)
            .frame(height: 36)
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(WatchLyControlStyle(cornerRadius: 18, hoverBrightness: 0.2))
        .fixedSize()
    }

    private func iconButton(
        _ symbol: String,
        size: CGFloat,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: 36, height: 36)
                .contentShape(Circle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 18, hoverBrightness: -0.25))
        .accessibilityLabel(label)
        .help(hint)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityHidden(true)

            TextField("Movie or series title", text: $query)
                .textFieldStyle(.plain)
                .watchLyFont(size: 15, relativeTo: .body)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .autocorrectionDisabled()
                .focused($isFieldFocused)
                .accessibilityLabel("Search movies and series")

            Button {
                if query.isEmpty {
                    onCloseSearch()
                } else {
                    query = ""
                    isFieldFocused = true
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Circle())
            }
            .buttonStyle(WatchLyControlStyle(cornerRadius: 14))
            .keyboardShortcut(respondsToEscape ? .cancelAction : nil)
            .accessibilityLabel(query.isEmpty ? "Close search" : "Clear search")
            .help(query.isEmpty ? "Close search (Esc)" : "Clear search (Esc)")
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .frame(minWidth: 200, maxWidth: 346)
        .frame(height: 44)
        .background(.black.opacity(0.5), in: Capsule())
        .overlay(
            Capsule().strokeBorder(
                isFieldFocused ? WatchLyTheme.focusRing : WatchLyTheme.borderInteractive,
                lineWidth: 1
            )
        )
        .onAppear { isFieldFocused = true }
    }
}

// MARK: - Scroll Threshold

private let scrollThreshold: CGFloat = 12

struct ScrollThresholdObserver: ViewModifier {
    @Binding var isScrolled: Bool

    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > scrollThreshold
            } action: { _, scrolled in
                isScrolled = scrolled
            }
        } else {
            content
                .coordinateSpace(name: "watchly-scroll")
                .onPreferenceChange(ScrollOffsetPreferenceKey.self) { offset in
                    let scrolled = offset > scrollThreshold
                    if isScrolled != scrolled { isScrolled = scrolled }
                }
        }
    }
}

extension View {
    /// Reports the scrolled distance on macOS 14, where scroll geometry is not available.
    @ViewBuilder
    func scrollThresholdMarker() -> some View {
        if #available(macOS 15.0, *) {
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
#Preview("WatchLy Mac") {
    ContentView(store: WatchLyStore(), cloudSync: WatchLyCloudSyncService())
        .frame(width: 1280, height: 800)
        .preferredColorScheme(.dark)
}
#endif
