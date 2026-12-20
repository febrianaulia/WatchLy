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

    // UI Presentation, Window & Scroll State (Bool threshold avoids 120fps rebuilds!)
    @State private var isHeaderScrolled = false
    @State private var isWindowFullScreen = false
    @State private var searchPresented = false
    @State private var settingsPresented = false
    @State private var selectedItem: MediaItem?
    @State private var activePlayback: PlaybackTarget?

    @Namespace private var navNamespace

    private var allGenresCombined: [MediaGenre] {
        var seen = Set<Int>()
        return (movieGenres + tvGenres).filter { seen.insert($0.id).inserted }
    }

    private var hasActiveCategoryFilter: Bool {
        (tab == .movies || tab == .series) && (selectedGenre != nil || indonesianFilter || animeFilter)
    }

    private var headerIsSolid: Bool {
        hasActiveCategoryFilter || tab == .myList || isHeaderScrolled
    }

    var body: some View {
        ZStack {
            WatchLyMacWindowConfigurator { fullScreen in
                if isWindowFullScreen != fullScreen {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isWindowFullScreen = fullScreen
                    }
                }
            }
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)

            Group {
                if tmdb.token.isEmpty {
                    WatchLyOnboardingView(tmdb: tmdb) {
                        Task { await loadAllInitialData() }
                    }
                } else {
                    mainCatalogShell
                }
            }

            // Full-Window Native macOS Video Player Overlay
            if let target = activePlayback {
                WatchLyPlayerView(
                    target: target,
                    initialProgress: store.progressFor(target.item)?.progress ?? 0.12,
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
                        withAnimation(.easeOut(duration: 0.2)) {
                            activePlayback = nil
                        }
                    }
                )
                .ignoresSafeArea()
                .transition(.opacity)
                .zIndex(80)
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
        .onReceive(NotificationCenter.default.publisher(for: .watchlyOpenSettings)) { _ in
            settingsPresented = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlyOpenSearch)) { _ in
            guard !tmdb.token.isEmpty, activePlayback == nil else { return }
            withAnimation(.snappy(duration: 0.24, extraBounce: 0.02)) {
                selectedItem = nil
                searchPresented = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlyRefreshCatalog)) { _ in
            guard !tmdb.token.isEmpty else { return }
            Task { await loadAllInitialData() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchlySelectTab)) { note in
            guard !tmdb.token.isEmpty, activePlayback == nil,
                  let raw = note.object as? String,
                  let targetTab = WatchLyTab(rawValue: raw) else { return }
            withAnimation(.snappy(duration: 0.28, extraBounce: 0.08)) {
                searchPresented = false
                selectedItem = nil
                tab = targetTab
                selectedGenre = nil
                indonesianFilter = false
                animeFilter = false
                isHeaderScrolled = false
            }
        }
    }

    // MARK: - Main Native macOS Netflix Shell

    private var mainCatalogShell: some View {
        GeometryReader { geo in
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
                                    tabContent(viewportSize: geo.size)
                                }
                            }
                            .padding(.bottom, 64)
                            .background {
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
                            if #available(macOS 15.0, *) { return }
                            let next = value > 24
                            if isHeaderScrolled != next {
                                withAnimation(.easeOut(duration: 0.22)) {
                                    isHeaderScrolled = next
                                }
                            }
                        }
                        .ignoresSafeArea(edges: .top)

                        // Pinned Floating Liquid Glass Top Header aligned symmetrically with macOS Traffic Lights
                        floatingTopBar(viewportWidth: geo.size.width) {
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

                // Dedicated Full Netflix Search Experience Overlay
                if searchPresented {
                    WatchLySearchView(
                        tmdb: tmdb,
                        trending: trending,
                        movieGenres: movieGenres,
                        isFullScreen: isWindowFullScreen,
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
                    .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
                    .zIndex(50)
                }

                // Wide & Tall Netflix Cinema Detail Modal Overlay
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
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(60)
                }
            }
            .animation(.spring(response: 0.30, dampingFraction: 0.86), value: selectedItem != nil)
        }
    }

    // MARK: - Floating Transparent-to-Smoke macOS Liquid Glass Header (Symmetrical 3-Zone Layout)

    private func floatingTopBar(
        viewportWidth: CGFloat,
        onTapLogo: @escaping () -> Void,
        onSelectTab: @escaping (WatchLyTab) -> Void
    ) -> some View {
        let useCenteredNav = viewportWidth >= 1140

        return VStack(spacing: 0) {
            ZStack {
                WatchLyWindowDragSurface()

                WatchLyGlassGroup(spacing: 12) {
                    ZStack {
                        // Left Brand Lockup & Right Utility Pills (pixel-aligned to traffic-light centerline y = 22)
                        HStack(spacing: 16) {
                            Button(action: onTapLogo) {
                                WatchLyBrandLockup(
                                    iconSize: 30,
                                    fontSize: 17,
                                    showWordmark: true,
                                    showGlow: false,
                                    showSnowSparkles: true,
                                    showTextShimmer: true
                                )
                                .padding(.horizontal, 8)
                                .frame(height: 36)
                            }
                            .buttonStyle(.plain)

                            if !useCenteredNav {
                                topNavigationPill(onSelectTab: onSelectTab)
                                    .padding(.leading, 4)
                            }

                            Spacer(minLength: 12)

                            HStack(spacing: 10) {
                                Button {
                                    withAnimation(.snappy(duration: 0.26, extraBounce: 0.02)) {
                                        searchPresented = true
                                    }
                                } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: "magnifyingglass")
                                            .font(.system(size: 13, weight: .bold))
                                        Text("Search")
                                            .font(.system(size: 13, weight: .semibold))
                                        Text("⌘F")
                                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.48))
                                            .padding(.leading, 1)
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .frame(height: 36)
                                    .watchLyLiquidGlass(.controlClear, in: Capsule())
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .help("Search Catalog (⌘F)")

                                Button { settingsPresented = true } label: {
                                    Image(systemName: "gearshape.fill")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .frame(width: 36, height: 36)
                                        .watchLyLiquidGlass(.controlClear, in: Circle())
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .help("Settings (⌘,)")
                            }
                        }

                        // Dead-Center Symmetrical Liquid Glass Navigation Pill
                        if useCenteredNav {
                            topNavigationPill(onSelectTab: onSelectTab)
                        }
                    }
                }
                .padding(.leading, isWindowFullScreen ? 24 : 96)
                .padding(.trailing, 24)
            }
            .frame(height: 52)
            .background {
                // Dedicated Smoky Cinema Header Bar (always readable, zero clutter behind controls)
                ZStack {
                    LinearGradient(
                        stops: [
                            .init(color: WatchLyTheme.canvas.opacity(headerIsSolid ? 0.98 : 0.94), location: 0.0),
                            .init(color: Color(red: 0.055, green: 0.055, blue: 0.072).opacity(headerIsSolid ? 0.95 : 0.86), location: 0.72),
                            .init(color: WatchLyTheme.canvas.opacity(headerIsSolid ? 0.92 : 0.76), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(.white.opacity(headerIsSolid ? 0.08 : 0.04))
                    .frame(height: 0.5)
            }

            // Soft downward smoke vignette blending smoothly into the Hero banner below
            LinearGradient(
                stops: [
                    .init(color: WatchLyTheme.canvas.opacity(headerIsSolid ? 0.78 : 0.52), location: 0.0),
                    .init(color: WatchLyTheme.canvas.opacity(headerIsSolid ? 0.34 : 0.16), location: 0.55),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 24)
            .allowsHitTesting(false)
        }
    }

    private func topNavigationPill(onSelectTab: @escaping (WatchLyTab) -> Void) -> some View {
        HStack(spacing: 2) {
            ForEach(WatchLyTab.allCases) { item in
                let isSelected = tab == item
                Button { onSelectTab(item) } label: {
                    Text(item.rawValue)
                        .font(.system(size: 13.5, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.80))
                        .padding(.horizontal, 15)
                        .frame(height: 32)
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
                .frame(height: 32)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .watchLyLiquidGlass(.dockClear, in: Capsule())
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
            (Text("Categories ") + Text(Image(systemName: "chevron.down")).font(.system(size: 9.5, weight: .bold)))
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.84))
        }
        .tint(.white)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    // MARK: - Tab Content Router

    @ViewBuilder
    private func tabContent(viewportSize: CGSize) -> some View {
        switch tab {
        case .home:
            homeContent(viewportSize: viewportSize)
        case .movies:
            moviesOrSeriesContent(isSeries: false, viewportSize: viewportSize)
        case .series:
            moviesOrSeriesContent(isSeries: true, viewportSize: viewportSize)
        case .myList:
            myListContent()
        }
    }

    // MARK: - Home Tab

    private func homeContent(viewportSize: CGSize) -> some View {
        VStack(alignment: .leading, spacing: 34) {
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
            .padding(.top, 52)

            quickGenreStrip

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

            if !trending.isEmpty {
                LandscapeCarouselRow(
                    title: "Trending Now",
                    badge: "HOT",
                    items: trending,
                    canLoadMore: canLoadMoreTrending,
                    isLoadingMore: loadingMore,
                    onLoadMore: { Task { await loadMoreTrending() } },
                    onPlay: { playDirectly($0) }
                ) { selectedItem = $0 }
            }

            if !popularMovies.isEmpty {
                Top10CarouselRow(title: "Top 10 Movies Today", items: popularMovies, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }

            if !indonesianMovies.isEmpty {
                LandscapeCarouselRow(
                    title: "Indonesian",
                    badge: "ID",
                    items: indonesianMovies,
                    onPlay: { playDirectly($0) }
                ) { selectedItem = $0 }
            }

            if !popularSeries.isEmpty {
                Top10CarouselRow(title: "Top 10 TV Series Today", items: popularSeries, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }

            if !animeSeries.isEmpty {
                LandscapeCarouselRow(
                    title: "Anime",
                    badge: "JP",
                    items: animeSeries,
                    onPlay: { playDirectly($0) }
                ) { selectedItem = $0 }
            }

            if !nowPlayingMovies.isEmpty {
                PosterCarouselRow(title: "Now Playing in Theaters", items: nowPlayingMovies, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }

            if !topRatedSeries.isEmpty {
                LandscapeCarouselRow(title: "Binge-Worthy TV Series", items: topRatedSeries, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }

            if !topRatedMovies.isEmpty {
                PosterCarouselRow(title: "Critically Acclaimed Movies", items: topRatedMovies, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }

            if !upcomingMovies.isEmpty {
                PosterCarouselRow(title: "Coming Soon", items: upcomingMovies, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }

            if !store.myList.isEmpty {
                PosterCarouselRow(title: "My List", items: store.myList, onPlay: { playDirectly($0) }) {
                    selectedItem = $0
                }
            }
        }
    }

    private var quickGenreStrip: some View {
        HomeGenreRail(
            genres: movieGenres,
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
                genrePill(title, icon: icon, active: active, action: action)
            }
        )
    }

    // MARK: - Movies & Series Tabs

    private func moviesOrSeriesContent(isSeries: Bool, viewportSize: CGSize) -> some View {
        let heroPool = isSeries ? popularSeries : popularMovies
        let genres = isSeries ? tvGenres : movieGenres
        let hPad: CGFloat = 36

        return VStack(alignment: .leading, spacing: 28) {
            if !hasActiveCategoryFilter {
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
                .padding(.top, 52)
            } else {
                Spacer().frame(height: 92)
            }

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    Text(categoryHeaderTitle(isSeries: isSeries))
                        .font(.system(size: 30, weight: .bold, design: .default))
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

                HomeGenreRail(
                    genres: genres,
                    selectedGenreId: selectedGenre?.id,
                    indonesianActive: indonesianFilter,
                    animeActive: animeFilter,
                    onAll: {
                        selectedGenre = nil
                        indonesianFilter = false
                        animeFilter = false
                        filteredItems = []
                    },
                    onIndonesian: {
                        openIndonesianCatalog(for: isSeries ? .series : .movies)
                    },
                    onAnime: {
                        openAnimeCatalog(for: isSeries ? .series : .movies)
                    },
                    onSelectGenre: { genre in
                        openGenreCatalog(genre, for: isSeries ? .series : .movies)
                    },
                    pillBuilder: { title, icon, active, action in
                        genrePill(title, icon: icon, active: active, action: action)
                    }
                )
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
                        onLoadMore: { Task { await loadMoreCategory() } },
                        onPlay: { playDirectly($0) }
                    ) { selectedItem = $0 }
                }
            } else if isSeries {
                if !popularSeries.isEmpty {
                    Top10CarouselRow(title: "Top 10 TV Series Today", items: popularSeries, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !indonesianSeries.isEmpty {
                    LandscapeCarouselRow(title: "Indonesian", badge: "ID", items: indonesianSeries, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !animeSeries.isEmpty {
                    LandscapeCarouselRow(title: "Anime", badge: "JP", items: animeSeries, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !topRatedSeries.isEmpty {
                    LandscapeCarouselRow(title: "Critically Acclaimed Series", items: topRatedSeries, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !onTheAirSeries.isEmpty {
                    PosterCarouselRow(title: "Currently Airing", items: onTheAirSeries, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !popularSeries.isEmpty {
                    PosterCarouselRow(title: "Popular Series", items: popularSeries, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
            } else {
                if !popularMovies.isEmpty {
                    Top10CarouselRow(title: "Top 10 Movies Today", items: popularMovies, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !indonesianMovies.isEmpty {
                    LandscapeCarouselRow(title: "Indonesian", badge: "ID", items: indonesianMovies, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !animeMovies.isEmpty {
                    LandscapeCarouselRow(title: "Anime", badge: "JP", items: animeMovies, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !nowPlayingMovies.isEmpty {
                    LandscapeCarouselRow(title: "Now Playing in Theaters", items: nowPlayingMovies, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !topRatedMovies.isEmpty {
                    PosterCarouselRow(title: "Critically Acclaimed Movies", items: topRatedMovies, onPlay: { playDirectly($0) }) { selectedItem = $0 }
                }
                if !upcomingMovies.isEmpty {
                    PosterCarouselRow(title: "Coming Soon", items: upcomingMovies, onPlay: { playDirectly($0) }) { selectedItem = $0 }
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

    private func myListContent() -> some View {
        let hPad: CGFloat = 36
        let displayed: [MediaItem] = {
            switch myListFilter {
            case .all: return store.myList
            case .movies: return store.myList.filter { !$0.isTV }
            case .series: return store.myList.filter { $0.isTV }
            }
        }()

        return VStack(alignment: .leading, spacing: 26) {
            Spacer().frame(height: 92)

            HStack(alignment: .center, spacing: 12) {
                Text("My List")
                    .font(.system(size: 32, weight: .bold, design: .default))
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

                if !store.myList.isEmpty {
                    myListFilterPills
                }
            }
            .padding(.horizontal, hPad)

            if store.myList.isEmpty {
                VStack(spacing: 16) {
                    Image("WatchLyLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 68, height: 68)
                        .opacity(0.88)

                    Text("Your WatchLy list is empty")
                        .font(.system(size: 22, weight: .bold, design: .default))
                        .tracking(-0.3)
                        .foregroundStyle(.white)

                    Text("Click + My List on any movie or TV series to save it here for quick access.")
                        .font(.system(size: 15))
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
                    .watchLyHoverLift()
                    .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 90)
            } else if displayed.isEmpty {
                Text("No saved \(myListFilter.rawValue.lowercased()) yet.")
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(WatchLyTheme.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 80)
            } else {
                CatalogPosterGrid(items: displayed, onPlay: { playDirectly($0) }) { selectedItem = $0 }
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

    private func genrePill(_ title: String, icon: String? = nil, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(active ? .white : WatchLyTheme.netflixRed)
                }
                Text(title)
                    .font(.system(size: 13.5, weight: active ? .bold : .medium))
            }
            .foregroundStyle(active ? .white : .white.opacity(0.84))
            .padding(.horizontal, 19)
            .frame(height: 38)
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
        .watchLyHoverLift()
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
        if #available(macOS 15.0, *) {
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
    var selectedGenreId: Int? = nil
    var indonesianActive: Bool = false
    var animeActive: Bool = false
    let onAll: () -> Void
    let onIndonesian: () -> Void
    let onAnime: () -> Void
    let onSelectGenre: (MediaGenre) -> Void
    @ViewBuilder let pillBuilder: (String, String?, Bool, @escaping () -> Void) -> Pill

    var body: some View {
        MacHorizontalArrowScrollView(compactArrows: true) {
            HStack(spacing: 10) {
                pillBuilder("All", nil, selectedGenreId == nil && !indonesianActive && !animeActive, onAll)

                pillBuilder("Indonesian", "sparkles", indonesianActive, onIndonesian)

                pillBuilder("Anime", "star.fill", animeActive, onAnime)

                ForEach(genres) { genre in
                    pillBuilder(genre.name, nil, selectedGenreId == genre.id) {
                        onSelectGenre(genre)
                    }
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 2)
        }
    }
}

#if DEBUG
#Preview("WatchLy Mac") {
    ContentView()
        .frame(width: 1280, height: 800)
        .preferredColorScheme(.dark)
}
#endif
