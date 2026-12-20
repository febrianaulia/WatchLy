import SwiftUI

private enum WatchLyTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case series = "Series"
    case movies = "Movies"
    case myList = "My List"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .series: return "tv.fill"
        case .movies: return "film.fill"
        case .myList: return "bookmark.fill"
        }
    }
}

private enum MyListFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case movies = "Movies"
    case series = "Series"
    var id: String { rawValue }
}

struct ContentView: View {
    @StateObject private var tmdb = TMDBService()
    @StateObject private var store = WatchLyStore()

    @State private var tab: WatchLyTab = .home
    @State private var myListFilter: MyListFilter = .all

    // Dashboard Catalog Data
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

    // Genres & Filtered Catalog State
    @State private var movieGenres: [MediaGenre] = []
    @State private var tvGenres: [MediaGenre] = []
    @State private var selectedGenre: MediaGenre?
    @State private var indonesianFilter = false
    @State private var animeFilter = false
    @State private var filteredItems: [MediaItem] = []
    @State private var categoryPage = 1
    @State private var hasMoreCategory = true
    @State private var trendingPage = 1
    @State private var canLoadMoreTrending = true

    // Loading & Error States
    @State private var initialLoading = false
    @State private var loadingCategory = false
    @State private var loadingMore = false
    @State private var errorMessage: String?

    // UI Presentation & Scroll State (Bool threshold avoids 120fps ContentView rebuilds!)
    @State private var isHeaderScrolled = false
    @State private var searchPresented = false
    @State private var settingsPresented = false
    @State private var selectedItem: MediaItem?
    @State private var activePlayback: PlaybackTarget?

    @Namespace private var navNamespace

    private var allGenresCombined: [MediaGenre] {
        var seen = Set<Int>()
        return (movieGenres + tvGenres).filter { seen.insert($0.id).inserted }
    }

    private var activeGenresForTab: [MediaGenre] {
        tab == .series ? tvGenres : movieGenres
    }

    private var hasActiveCategoryFilter: Bool {
        (tab == .movies || tab == .series) && (selectedGenre != nil || indonesianFilter || animeFilter)
    }

    private var headerIsSolid: Bool {
        hasActiveCategoryFilter || tab == .myList || isHeaderScrolled
    }

    var body: some View {
        Group {
            if tmdb.token.isEmpty {
                WatchLyOnboardingView(tmdb: tmdb) {
                    Task { await loadAllInitialData() }
                }
            } else {
                mainCatalogShell
            }
        }
        .background(WatchLyTheme.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {
            if !tmdb.token.isEmpty {
                await loadAllInitialData()
            }
        }
        .sheet(isPresented: $settingsPresented) {
            WatchLySettingsView(tmdb: tmdb, store: store) {
                Task { await loadAllInitialData() }
            }
        }
        .fullScreenCover(item: $activePlayback) { target in
            WatchLyPlayerView(
                target: target,
                initialProgress: store.progressFor(target.item)?.progress ?? 0.12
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

    // MARK: - Main Netflix iPad Shell

    private var mainCatalogShell: some View {
        GeometryReader { geo in
            let isCompact = geo.size.width < 720
            let topSafeInset = geo.safeAreaInsets.top

            ZStack(alignment: .top) {
                WatchLyTheme.canvas.ignoresSafeArea()

                ScrollViewReader { scrollProxy in
                    ZStack(alignment: .top) {
                        ScrollView(showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 0) {
                                Color.clear
                                    .frame(height: 0)
                                    .id("watchly-top")

                                if initialLoading && trending.isEmpty {
                                    HomeLoadingSkeleton()
                                } else if let errorMessage, trending.isEmpty {
                                    errorStateView(errorMessage)
                                } else {
                                    tabContent(viewportSize: geo.size, topSafeInset: topSafeInset, isCompact: isCompact)
                                }
                            }
                            .padding(.bottom, isCompact ? 112 : 56)
                            .background {
                                // iOS 17 fallback scroll probe attached to the full VStack so it is never culled
                                GeometryReader { vstackGeo in
                                    Color.clear.preference(
                                        key: ScrollOffsetPreferenceKey.self,
                                        value: max(0, -vstackGeo.frame(in: .named("watchly-scroll")).minY)
                                    )
                                }
                            }
                        }
                        .coordinateSpace(name: "watchly-scroll")
                        .modifier(ScrollThresholdObserver(isScrolled: $isHeaderScrolled))
                        .onPreferenceChange(ScrollOffsetPreferenceKey.self) { value in
                            if #available(iOS 18.0, *) { return }
                            let next = value > 24
                            if isHeaderScrolled != next {
                                withAnimation(.easeOut(duration: 0.22)) {
                                    isHeaderScrolled = next
                                }
                            }
                        }
                        .ignoresSafeArea(edges: .top)
                        .refreshable {
                            await loadAllInitialData()
                        }

                        // Pinned Top Navigation Bar extending flush to y = 0 behind Status Bar
                        floatingTopBar(isCompact: isCompact, topSafeInset: topSafeInset) {
                            tab = .home
                            selectedGenre = nil
                            indonesianFilter = false
                            animeFilter = false
                            isHeaderScrolled = false
                            withAnimation(.easeOut(duration: 0.25)) {
                                scrollProxy.scrollTo("watchly-top", anchor: .top)
                            }
                        } onSelectTab: { picked in
                            withAnimation(.snappy(duration: 0.28, extraBounce: 0.08)) {
                                tab = picked
                            }
                            selectedGenre = nil
                            indonesianFilter = false
                            animeFilter = false
                            isHeaderScrolled = false
                            scrollProxy.scrollTo("watchly-top", anchor: .top)
                        }
                        .ignoresSafeArea(edges: .top)
                    }
                }
                .ignoresSafeArea(.keyboard)

                // Floating Apple Liquid Glass Bottom Tab Bar in Compact/Split View
                if isCompact {
                    VStack {
                        Spacer()
                        liquidGlassBottomBar(bottomInset: geo.safeAreaInsets.bottom)
                    }
                    .ignoresSafeArea(edges: .bottom)
                    .ignoresSafeArea(.keyboard)
                }

                // Dedicated Full Netflix Search Experience Overlay (Silky 120fps Bloom, Zero Curtain Slam)
                if searchPresented {
                    WatchLySearchView(
                        tmdb: tmdb,
                        trending: trending,
                        movieGenres: movieGenres,
                        onSelectItem: { item in
                            selectedItem = item
                        },
                        onPlayItem: { item in
                            playDirectly(item)
                        },
                        onPickCategory: { pick in
                            withAnimation(.snappy(duration: 0.24)) {
                                searchPresented = false
                            }
                            switch pick {
                            case .indonesian:
                                openIndonesianCatalog(for: .movies)
                            case .anime:
                                openAnimeCatalog(for: .series)
                            case .genre(let genre):
                                openGenreCatalog(genre, for: .movies)
                            }
                        },
                        onDismiss: {
                            withAnimation(.snappy(duration: 0.22)) {
                                searchPresented = false
                            }
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
                    .zIndex(50)
                }

                // True Wide & Tall Netflix Cinema Detail Modal Overlay
                if let detailItem = selectedItem {
                    WatchLyDetailView(
                        item: detailItem,
                        tmdb: tmdb,
                        store: store,
                        onPlay: { target in
                            withAnimation(.easeOut(duration: 0.18)) {
                                selectedItem = nil
                            }
                            activePlayback = target
                        },
                        onClose: {
                            withAnimation(.easeOut(duration: 0.2)) {
                                selectedItem = nil
                            }
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    .zIndex(60)
                }
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.86), value: selectedItem != nil)
        }
    }

    // MARK: - Floating Transparent-to-Frosted Netflix Header

    private func floatingTopBar(
        isCompact: Bool,
        topSafeInset: CGFloat,
        onTapLogo: @escaping () -> Void,
        onSelectTab: @escaping (WatchLyTab) -> Void
    ) -> some View {
        VStack(spacing: 0) {
            WatchLyGlassGroup(spacing: isCompact ? 8 : 14) {
                HStack(spacing: isCompact ? 12 : 24) {
                    Button(action: onTapLogo) {
                        WatchLyBrandLockup(iconSize: isCompact ? 28 : 32, fontSize: isCompact ? 15.5 : 17.5)
                    }
                    .buttonStyle(.plain)

                    if !isCompact {
                        // Unified iPadOS 26/27 Liquid Glass Navigation Capsule Dock (zero extra shadows!)
                        HStack(spacing: 2) {
                            ForEach(WatchLyTab.allCases) { item in
                                let isSelected = tab == item
                                Button { onSelectTab(item) } label: {
                                    Text(item.rawValue)
                                        .font(.system(size: 14.5, weight: isSelected ? .bold : .medium))
                                        .foregroundStyle(isSelected ? .white : .white.opacity(0.78))
                                        .padding(.horizontal, 16)
                                        .frame(height: 36)
                                        .background {
                                            if isSelected {
                                                Capsule()
                                                    .fill(.white.opacity(0.22))
                                                    .matchedGeometryEffect(id: "nav-indicator", in: navNamespace)
                                            }
                                        }
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }

                            categoriesDropdownMenu
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                        }
                        .padding(.horizontal, 5)
                        .padding(.vertical, 4)
                        .watchLyLiquidGlass(.dockClear, in: Capsule())
                    }

                    Spacer()

                    HStack(spacing: isCompact ? 8 : 10) {
                        if isCompact {
                            Menu {
                                Button {
                                    openIndonesianCatalog(for: tab == .series ? .series : .movies)
                                } label: {
                                    Label("Indonesian", systemImage: "sparkles")
                                }
                                Button {
                                    openAnimeCatalog(for: tab == .movies ? .movies : .series)
                                } label: {
                                    Label("Anime", systemImage: "star.fill")
                                }
                                if !movieGenres.isEmpty {
                                    Section("Movie Genres") {
                                        ForEach(movieGenres) { genre in
                                            Button(genre.name) {
                                                openGenreCatalog(genre, for: .movies)
                                            }
                                        }
                                    }
                                }
                                if !tvGenres.isEmpty {
                                    Section("Series Genres") {
                                        ForEach(tvGenres) { genre in
                                            Button(genre.name) {
                                                openGenreCatalog(genre, for: .series)
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Image(systemName: "line.3.horizontal.decrease.circle")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 38, height: 38)
                                    .watchLyLiquidGlass(.controlClear, in: Circle())
                            }
                            .accessibilityLabel("Categories")
                        }

                        Button {
                            withAnimation(.snappy(duration: 0.28, extraBounce: 0.02)) {
                                searchPresented = true
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 15, weight: .bold))
                                if !isCompact {
                                    Text("Search")
                                        .font(.system(size: 14, weight: .semibold))
                                }
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, isCompact ? 0 : 18)
                            .frame(width: isCompact ? 38 : nil, height: isCompact ? 38 : 42)
                            .watchLyLiquidGlass(.controlClear, in: Capsule())
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                        .accessibilityLabel("Search")

                        Button { settingsPresented = true } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: isCompact ? 15.5 : 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: isCompact ? 38 : 42, height: isCompact ? 38 : 42)
                                .watchLyLiquidGlass(.controlClear, in: Circle())
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                        .accessibilityLabel("Settings")
                    }
                }
            }
            .padding(.horizontal, isCompact ? 16 : 36)
            .padding(.top, max(topSafeInset, 22) + (isCompact ? 4 : 8))
            .padding(.bottom, isCompact ? 10 : 14)
            .background {
                // Clean smoke gradient only — NO double .ultraThinMaterial behind Liquid Glass!
                ZStack {
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.86), location: 0.0),
                            .init(color: Color.black.opacity(0.45), location: 0.65),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    WatchLyTheme.canvas
                        .opacity(headerIsSolid ? 0.92 : 0.0)
                }
            }

            // Soft downward smoky vignette when scrolled (single smooth Bool transition)
            LinearGradient(
                colors: [
                    Color.black.opacity(headerIsSolid ? 0.58 : 0.0),
                    .clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 20)
            .allowsHitTesting(false)
        }
    }

    private var categoriesDropdownMenu: some View {
        Menu {
            Button {
                openIndonesianCatalog(for: tab == .series ? .series : .movies)
            } label: {
                Label("Indonesian", systemImage: "sparkles")
            }

            Button {
                openAnimeCatalog(for: tab == .movies ? .movies : .series)
            } label: {
                Label("Anime", systemImage: "star.fill")
            }

            if !movieGenres.isEmpty {
                Section("Movie Genres") {
                    ForEach(movieGenres) { genre in
                        Button(genre.name) {
                            openGenreCatalog(genre, for: .movies)
                        }
                    }
                }
            }

            if !tvGenres.isEmpty {
                Section("Series Genres") {
                    ForEach(tvGenres) { genre in
                        Button(genre.name) {
                            openGenreCatalog(genre, for: .series)
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text("Categories")
                    .font(.system(size: 15, weight: .medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(.white.opacity(0.84))
            .shadow(color: .black.opacity(0.55), radius: 4, y: 1)
            .padding(.bottom, 2)
        }
    }

    // MARK: - Tab Content Router

    @ViewBuilder
    private func tabContent(viewportSize: CGSize, topSafeInset: CGFloat, isCompact: Bool) -> some View {
        switch tab {
        case .home:
            homeContent(viewportSize: viewportSize, isCompact: isCompact)
        case .movies:
            moviesOrSeriesContent(isSeries: false, viewportSize: viewportSize, topSafeInset: topSafeInset, isCompact: isCompact)
        case .series:
            moviesOrSeriesContent(isSeries: true, viewportSize: viewportSize, topSafeInset: topSafeInset, isCompact: isCompact)
        case .myList:
            myListContent(topSafeInset: topSafeInset, isCompact: isCompact)
        }
    }

    // MARK: - Home Tab (Full Netflix Cinema Experience)

    private func homeContent(viewportSize: CGSize, isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: isCompact ? 24 : 34) {
            // 1. Edge-to-Edge Auto-Rotating Hero Billboard
            WatchLyHeroView(
                items: trending,
                genres: allGenresCombined,
                viewportSize: viewportSize,
                tmdb: tmdb,
                store: store,
                isAutoSlidePaused: searchPresented || selectedItem != nil || activePlayback != nil || settingsPresented,
                onPlay: { playDirectly($0) },
                onMoreInfo: { selectedItem = $0 }
            )

            // 2. Quick Netflix Genre Strip right below Hero
            quickGenreStrip(isCompact: isCompact)

            // 3. Continue Watching Row (Appears automatically once user plays anything!)
            if !store.continueWatching.isEmpty {
                ContinueWatchingRow(
                    entries: store.continueWatching,
                    onResume: { entry in
                        activePlayback = entry.playbackTarget
                    },
                    onInfo: { selectedItem = $0 },
                    onRemove: { entry in
                        withAnimation(.easeOut(duration: 0.22)) {
                            store.removeFromContinueWatching(entry)
                        }
                    }
                )
            }

            // 4. Trending Now (Wide 16:9 Cinema Cards + Load More)
            if !trending.isEmpty {
                LandscapeCarouselRow(
                    title: "Trending Now",
                    badge: "HOT",
                    items: trending,
                    canLoadMore: canLoadMoreTrending,
                    isLoadingMore: loadingMore,
                    onLoadMore: { Task { await loadMoreTrending() } }
                ) { selectedItem = $0 }
            }

            // 5. Iconic Netflix Giant-Numbered Top 10 Movies
            if !popularMovies.isEmpty {
                Top10CarouselRow(title: "Top 10 Movies Today", items: popularMovies) {
                    selectedItem = $0
                }
            }

            // 6. Indonesian (Wide 16:9 Cards)
            if !indonesianMovies.isEmpty {
                LandscapeCarouselRow(
                    title: "Indonesian",
                    badge: "ID",
                    items: indonesianMovies
                ) { selectedItem = $0 }
            }

            // 7. Iconic Netflix Giant-Numbered Top 10 Series
            if !popularSeries.isEmpty {
                Top10CarouselRow(title: "Top 10 TV Series Today", items: popularSeries) {
                    selectedItem = $0
                }
            }

            // 7b. Anime (Wide 16:9 Cards)
            if !animeSeries.isEmpty {
                LandscapeCarouselRow(
                    title: "Anime",
                    badge: "JP",
                    items: animeSeries
                ) { selectedItem = $0 }
            }

            // 8. Now Playing in Theaters (Crisp 2:3 Tall Posters)
            if !nowPlayingMovies.isEmpty {
                PosterCarouselRow(title: "Now Playing in Theaters", items: nowPlayingMovies) {
                    selectedItem = $0
                }
            }

            // 9. Binge-Worthy TV Series (Wide 16:9 Cards)
            if !topRatedSeries.isEmpty {
                LandscapeCarouselRow(title: "Binge-Worthy TV Series", items: topRatedSeries) {
                    selectedItem = $0
                }
            }

            // 10. Critically Acclaimed Movies (Crisp 2:3 Tall Posters)
            if !topRatedMovies.isEmpty {
                PosterCarouselRow(title: "Critically Acclaimed Movies", items: topRatedMovies) {
                    selectedItem = $0
                }
            }

            // 11. Coming Soon / Upcoming
            if !upcomingMovies.isEmpty {
                PosterCarouselRow(title: "Coming Soon", items: upcomingMovies) {
                    selectedItem = $0
                }
            }

            // 12. My List Row (If user has saved titles)
            if !store.myList.isEmpty {
                PosterCarouselRow(title: "My List", items: store.myList) {
                    selectedItem = $0
                }
            }
        }
    }

    private func quickGenreStrip(isCompact: Bool) -> some View {
        HomeGenreRail(
            genres: movieGenres,
            isCompact: isCompact,
            onAll: {
                selectedGenre = nil
                indonesianFilter = false
                animeFilter = false
            },
            onIndonesian: {
                openIndonesianCatalog(for: .movies)
            },
            onAnime: {
                openAnimeCatalog(for: .series)
            },
            onSelectGenre: { genre in
                openGenreCatalog(genre, for: .movies)
            },
            pillBuilder: { title, icon, active, action in
                genrePill(title, icon: icon, active: active, isCompact: isCompact, action: action)
            }
        )
    }

    // MARK: - Movies & Series Tabs

    private func moviesOrSeriesContent(isSeries: Bool, viewportSize: CGSize, topSafeInset: CGFloat, isCompact: Bool) -> some View {
        let heroPool = isSeries ? popularSeries : popularMovies
        let genres = isSeries ? tvGenres : movieGenres
        let hPad: CGFloat = isCompact ? 16 : 36

        return VStack(alignment: .leading, spacing: isCompact ? 22 : 28) {
            if !hasActiveCategoryFilter {
                // Dedicated Hero Billboard for Movies or Series
                WatchLyHeroView(
                    items: heroPool,
                    genres: genres,
                    viewportSize: viewportSize,
                    tmdb: tmdb,
                    store: store,
                    isAutoSlidePaused: searchPresented || selectedItem != nil || activePlayback != nil || settingsPresented,
                    onPlay: { playDirectly($0) },
                    onMoreInfo: { selectedItem = $0 }
                )
            } else {
                Spacer().frame(height: max(topSafeInset, 22) + (isCompact ? 62 : 76))
            }

            // Category Title + Filter Pills
            VStack(alignment: .leading, spacing: isCompact ? 12 : 16) {
                HStack(alignment: .center, spacing: 12) {
                    Text(categoryHeaderTitle(isSeries: isSeries))
                        .font(.system(size: isCompact ? 24 : 30, weight: .bold, design: .default))
                        .tracking(-0.5)
                        .foregroundStyle(.white)

                    if hasActiveCategoryFilter {
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) {
                                selectedGenre = nil
                                indonesianFilter = false
                                animeFilter = false
                                filteredItems = []
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11, weight: .bold))
                                Text("Clear")
                                    .font(.system(size: 12.5, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(WatchLyTheme.netflixRed, in: Capsule())
                        }
                        .buttonStyle(CinemaCardButtonStyle())
                    }

                    Spacer()
                }
                .padding(.horizontal, hPad)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: isCompact ? 8 : 10) {
                        genrePill("All", active: selectedGenre == nil && !indonesianFilter && !animeFilter, isCompact: isCompact) {
                            selectedGenre = nil
                            indonesianFilter = false
                            animeFilter = false
                            filteredItems = []
                        }

                        genrePill("Indonesian", icon: "sparkles", active: indonesianFilter, isCompact: isCompact) {
                            openIndonesianCatalog(for: isSeries ? .series : .movies)
                        }

                        genrePill("Anime", icon: "star.fill", active: animeFilter, isCompact: isCompact) {
                            openAnimeCatalog(for: isSeries ? .series : .movies)
                        }

                        ForEach(genres) { genre in
                            genrePill(genre.name, active: selectedGenre?.id == genre.id, isCompact: isCompact) {
                                openGenreCatalog(genre, for: isSeries ? .series : .movies)
                            }
                        }
                    }
                    .padding(.horizontal, hPad)
                }
            }

            if hasActiveCategoryFilter {
                if loadingCategory {
                    ProgressView()
                        .tint(WatchLyTheme.netflixRed)
                        .scaleEffect(1.2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 80)
                } else if let errorMessage {
                    errorStateView(errorMessage)
                } else if filteredItems.isEmpty {
                    Text("No titles found in this category.")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(WatchLyTheme.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 70)
                } else {
                    CatalogPosterGrid(
                        items: filteredItems,
                        canLoadMore: hasMoreCategory,
                        isLoadingMore: loadingMore,
                        onLoadMore: { Task { await loadMoreCategory() } }
                    ) { selectedItem = $0 }
                }
            } else if isSeries {
                if !popularSeries.isEmpty {
                    Top10CarouselRow(title: "Top 10 TV Series Today", items: popularSeries) { selectedItem = $0 }
                }
                if !indonesianSeries.isEmpty {
                    LandscapeCarouselRow(title: "Indonesian", badge: "ID", items: indonesianSeries) { selectedItem = $0 }
                }
                if !animeSeries.isEmpty {
                    LandscapeCarouselRow(title: "Anime", badge: "JP", items: animeSeries) { selectedItem = $0 }
                }
                if !topRatedSeries.isEmpty {
                    LandscapeCarouselRow(title: "Critically Acclaimed Series", items: topRatedSeries) { selectedItem = $0 }
                }
                if !onTheAirSeries.isEmpty {
                    PosterCarouselRow(title: "Currently Airing", items: onTheAirSeries) { selectedItem = $0 }
                }
                if !popularSeries.isEmpty {
                    PosterCarouselRow(title: "Popular Series", items: popularSeries) { selectedItem = $0 }
                }
            } else {
                if !popularMovies.isEmpty {
                    Top10CarouselRow(title: "Top 10 Movies Today", items: popularMovies) { selectedItem = $0 }
                }
                if !indonesianMovies.isEmpty {
                    LandscapeCarouselRow(title: "Indonesian", badge: "ID", items: indonesianMovies) { selectedItem = $0 }
                }
                if !animeMovies.isEmpty {
                    LandscapeCarouselRow(title: "Anime", badge: "JP", items: animeMovies) { selectedItem = $0 }
                }
                if !nowPlayingMovies.isEmpty {
                    LandscapeCarouselRow(title: "Now Playing in Theaters", items: nowPlayingMovies) { selectedItem = $0 }
                }
                if !topRatedMovies.isEmpty {
                    PosterCarouselRow(title: "Critically Acclaimed Movies", items: topRatedMovies) { selectedItem = $0 }
                }
                if !upcomingMovies.isEmpty {
                    PosterCarouselRow(title: "Coming Soon", items: upcomingMovies) { selectedItem = $0 }
                }
            }
        }
    }

    private func categoryHeaderTitle(isSeries: Bool) -> String {
        if indonesianFilter {
            return "Indonesian"
        }
        if animeFilter {
            return "Anime"
        }
        if let genre = selectedGenre {
            return "\(genre.name) \(isSeries ? "Series" : "Movies")"
        }
        return isSeries ? "TV Series" : "Movies"
    }

    // MARK: - My List Tab

    private func myListContent(topSafeInset: CGFloat, isCompact: Bool) -> some View {
        let hPad: CGFloat = isCompact ? 16 : 36
        let displayed: [MediaItem] = {
            switch myListFilter {
            case .all: return store.myList
            case .movies: return store.myList.filter { !$0.isTV }
            case .series: return store.myList.filter { $0.isTV }
            }
        }()

        return VStack(alignment: .leading, spacing: isCompact ? 20 : 26) {
            Spacer().frame(height: max(topSafeInset, 22) + (isCompact ? 62 : 76))

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    Text("My List")
                        .font(.system(size: isCompact ? 26 : 32, weight: .bold, design: .default))
                        .tracking(-0.6)
                        .foregroundStyle(.white)

                    if !store.myList.isEmpty {
                        Text("\(store.myList.count)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(WatchLyTheme.surfaceElevated, in: Capsule())
                    }

                    Spacer()

                    if !isCompact && !store.myList.isEmpty {
                        myListFilterPills
                    }
                }

                if isCompact && !store.myList.isEmpty {
                    myListFilterPills
                }
            }
            .padding(.horizontal, hPad)

            if store.myList.isEmpty {
                VStack(spacing: 16) {
                    Image("WatchLyLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: isCompact ? 56 : 68, height: isCompact ? 56 : 68)
                        .opacity(0.88)

                    Text("Your WatchLy list is empty")
                        .font(.system(size: isCompact ? 20 : 22, weight: .bold, design: .default))
                        .tracking(-0.3)
                        .foregroundStyle(.white)

                    Text("Tap + My List on any movie or TV series to save it here for quick access.")
                        .font(.system(size: isCompact ? 14 : 15))
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 420)

                    Button {
                        withAnimation { tab = .home }
                    } label: {
                        Text("Explore Trending Titles")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 24)
                            .frame(height: 44)
                            .background(.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, isCompact ? 64 : 90)
            } else if displayed.isEmpty {
                Text("No saved \(myListFilter.rawValue.lowercased()) yet.")
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(WatchLyTheme.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 80)
            } else {
                CatalogPosterGrid(items: displayed) { selectedItem = $0 }
            }
        }
    }

    private var myListFilterPills: some View {
        HStack(spacing: 8) {
            ForEach(MyListFilter.allCases) { option in
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { myListFilter = option }
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(myListFilter == option ? .black : .white.opacity(0.82))
                        .padding(.horizontal, 16)
                        .frame(height: 32)
                        .background(myListFilter == option ? Color.white : WatchLyTheme.surfaceElevated, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Shared UI Components

    private func genrePill(_ title: String, icon: String? = nil, active: Bool, isCompact: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: isCompact ? 10 : 11, weight: .bold))
                        .foregroundStyle(active ? .white : WatchLyTheme.netflixRed)
                }
                Text(title)
                    .font(.system(size: isCompact ? 12.5 : 13.5, weight: active ? .bold : .medium))
            }
            .foregroundStyle(active ? .white : .white.opacity(0.84))
            .padding(.horizontal, isCompact ? 15 : 19)
            .frame(height: isCompact ? 34 : 38)
            .background(
                active
                    ? LinearGradient(
                        colors: [
                            Color(red: 0.56, green: 0.14, blue: 0.10).opacity(0.75),
                            WatchLyTheme.netflixRed.opacity(0.38)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    : LinearGradient(
                        colors: [
                            WatchLyTheme.surfaceElevated.opacity(0.72),
                            WatchLyTheme.surface.opacity(0.92)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(
                        active ? Color(red: 0.96, green: 0.36, blue: 0.22).opacity(0.85) : .white.opacity(0.14),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(CinemaCardButtonStyle())
        .hoverEffect(.lift)
    }

    private func liquidGlassBottomBar(bottomInset: CGFloat) -> some View {
        // Pure floating crystal-clear Liquid Glass Dock — NO dark scrim behind it so posters optically refract through!
        WatchLyGlassGroup(spacing: 4) {
            HStack(spacing: 2) {
                ForEach(WatchLyTab.allCases) { item in
                    let isSelected = tab == item
                    Button {
                        withAnimation(.snappy(duration: 0.28, extraBounce: 0.08)) {
                            tab = item
                        }
                        selectedGenre = nil
                        indonesianFilter = false
                        animeFilter = false
                        isHeaderScrolled = false
                    } label: {
                        VStack(spacing: 3.5) {
                            Image(systemName: item.icon)
                                .font(.system(size: 19, weight: isSelected ? .semibold : .regular))
                                .symbolEffect(.bounce, value: isSelected)
                            Text(item.rawValue)
                                .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.72))
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(.white.opacity(0.22))
                                    .matchedGeometryEffect(id: "liquid-glass-tab-pill", in: navNamespace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .watchLyLiquidGlass(.dockClear, in: Capsule())
        }
        .padding(.horizontal, 18)
        .padding(.bottom, max(bottomInset, 10) + 4)
    }

    private func errorStateView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundStyle(WatchLyTheme.netflixRed)
            Text(message)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(WatchLyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
            HStack(spacing: 12) {
                Button {
                    Task { await loadAllInitialData() }
                } label: {
                    Text("Try Again")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 24)
                        .frame(height: 44)
                        .background(.white, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(CinemaCardButtonStyle())

                Button {
                    settingsPresented = true
                } label: {
                    Text("Open Settings")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(CinemaCardButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 140)
        .padding(.horizontal, 36)
    }

    // MARK: - Playback & Navigation Actions

    private func playDirectly(_ item: MediaItem) {
        if let saved = store.progressFor(item) {
            activePlayback = saved.playbackTarget
        } else {
            activePlayback = PlaybackTarget(item: item, season: 1, episode: 1, episodeTitle: nil, totalEpisodesInSeason: nil)
        }
    }

    private func openIndonesianCatalog(for targetTab: WatchLyTab) {
        tab = targetTab
        selectedGenre = nil
        indonesianFilter = true
        animeFilter = false
        categoryPage = 1
        Task { await loadFilteredCategory() }
    }

    private func openAnimeCatalog(for targetTab: WatchLyTab) {
        tab = targetTab
        selectedGenre = nil
        indonesianFilter = false
        animeFilter = true
        categoryPage = 1
        Task { await loadFilteredCategory() }
    }

    private func openGenreCatalog(_ genre: MediaGenre, for targetTab: WatchLyTab) {
        tab = targetTab
        selectedGenre = genre
        indonesianFilter = false
        animeFilter = false
        categoryPage = 1
        Task { await loadFilteredCategory() }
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
    private func loadFilteredCategory() async {
        guard !tmdb.token.isEmpty, hasActiveCategoryFilter else { return }
        loadingCategory = true
        errorMessage = nil
        categoryPage = 1
        defer { loadingCategory = false }

        do {
            if indonesianFilter {
                filteredItems = tab == .series
                    ? try await tmdb.indonesianSeries(page: 1)
                    : try await tmdb.indonesianMovies(page: 1)
            } else if animeFilter {
                filteredItems = tab == .series
                    ? try await tmdb.animeSeries(page: 1)
                    : try await tmdb.animeMovies(page: 1)
            } else if let genre = selectedGenre {
                filteredItems = try await tmdb.discover(tab == .series ? "tv" : "movie", genreId: genre.id, page: 1)
            }
            hasMoreCategory = filteredItems.count >= 20
        } catch {
            filteredItems = []
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadMoreCategory() async {
        guard !loadingMore, hasMoreCategory else { return }
        loadingMore = true
        defer { loadingMore = false }

        do {
            let next = categoryPage + 1
            let nextItems: [MediaItem]
            if indonesianFilter {
                nextItems = tab == .series
                    ? try await tmdb.indonesianSeries(page: next)
                    : try await tmdb.indonesianMovies(page: next)
            } else if animeFilter {
                nextItems = tab == .series
                    ? try await tmdb.animeSeries(page: next)
                    : try await tmdb.animeMovies(page: next)
            } else if let genre = selectedGenre {
                nextItems = try await tmdb.discover(tab == .series ? "tv" : "movie", genreId: genre.id, page: next)
            } else {
                return
            }
            filteredItems = uniqueItems(filteredItems + nextItems)
            categoryPage = next
            hasMoreCategory = nextItems.count >= 20
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadMoreTrending() async {
        guard !loadingMore, canLoadMoreTrending else { return }
        loadingMore = true
        defer { loadingMore = false }

        do {
            let next = trendingPage + 1
            let nextItems = try await tmdb.list("trending/all/week", page: next)
            trending = uniqueItems(trending + nextItems)
            trendingPage = next
            canLoadMoreTrending = nextItems.count >= 20
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func uniqueItems(_ values: [MediaItem]) -> [MediaItem] {
        var ids = Set<String>()
        return values.filter { ids.insert("\($0.tmdbType)-\($0.id)").inserted }
    }
}

private struct ScrollThresholdObserver: ViewModifier {
    @Binding var isScrolled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geo in
                (geo.contentOffset.y + geo.contentInsets.top) > 24
            } action: { _, newValue in
                if isScrolled != newValue {
                    withAnimation(.easeOut(duration: 0.22)) {
                        isScrolled = newValue
                    }
                }
            }
        } else {
            content
        }
    }
}

private struct HomeGenreRail<Pill: View>: View {
    let genres: [MediaGenre]
    let isCompact: Bool
    let onAll: () -> Void
    let onIndonesian: () -> Void
    let onAnime: () -> Void
    let onSelectGenre: (MediaGenre) -> Void
    @ViewBuilder let pillBuilder: (String, String?, Bool, @escaping () -> Void) -> Pill

    @State private var scrollStep = 0

    private var totalItems: Int { genres.count + 3 }
    private var maxStep: Int { max(0, totalItems - 5) }

    var body: some View {
        ScrollViewReader { proxy in
            ZStack {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: isCompact ? 8 : 10) {
                        pillBuilder("All", nil, true, onAll)
                            .id(0)

                        pillBuilder("Indonesian", "sparkles", false, onIndonesian)
                            .id(1)

                        pillBuilder("Anime", "star.fill", false, onAnime)
                            .id(2)

                        ForEach(Array(genres.enumerated()), id: \.element.id) { idx, genre in
                            pillBuilder(genre.name, nil, false) {
                                onSelectGenre(genre)
                            }
                            .id(idx + 3)
                        }
                    }
                    .padding(.leading, isCompact ? 16 : 36)
                    .padding(.trailing, isCompact ? 16 : 72)
                }
                .onChange(of: scrollStep) { _, target in
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(target, anchor: .leading)
                    }
                }

                if !isCompact {
                    HStack {
                        if scrollStep > 0 {
                            HStack(spacing: 0) {
                                Button {
                                    scrollStep = max(0, scrollStep - 4)
                                } label: {
                                    railArrow("chevron.left")
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .padding(.leading, 14)
                                .background(WatchLyTheme.canvas)

                                LinearGradient(
                                    colors: [WatchLyTheme.canvas, .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: 28, height: 42)
                                .allowsHitTesting(false)
                            }
                            .transition(.opacity)
                        }

                        Spacer()

                        if maxStep > 0 && scrollStep < maxStep {
                            HStack(spacing: 0) {
                                LinearGradient(
                                    colors: [.clear, WatchLyTheme.canvas],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                .frame(width: 34, height: 42)
                                .allowsHitTesting(false)

                                Button {
                                    scrollStep = min(maxStep, scrollStep + 4)
                                } label: {
                                    railArrow("chevron.right")
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .padding(.trailing, 16)
                                .background(WatchLyTheme.canvas)
                            }
                            .transition(.opacity)
                        }
                    }
                    .animation(.easeOut(duration: 0.2), value: scrollStep)
                }
            }
        }
    }

    private func railArrow(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white.opacity(0.92))
            .frame(width: 36, height: 36)
            .background(WatchLyTheme.surfaceElevated, in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
    }
}

#if DEBUG
#Preview("WatchLy iPad", traits: .landscapeLeft) {
    ContentView()
        .preferredColorScheme(.dark)
}
#endif
