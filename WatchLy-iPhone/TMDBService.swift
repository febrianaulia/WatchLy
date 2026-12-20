import Foundation
import Combine

// MARK: - Core Media Models

struct MediaItem: Identifiable, Codable, Hashable {
    let id: Int
    let title: String?
    let name: String?
    let overview: String?
    let posterPath: String?
    let backdropPath: String?
    let voteAverage: Double?
    let releaseDate: String?
    let firstAirDate: String?
    let mediaType: String?
    let genreIds: [Int]?
    let originalLanguage: String?
    let popularity: Double?

    var isTV: Bool {
        mediaType == "tv" || (title == nil && name != nil)
    }

    var tmdbType: String { isTV ? "tv" : "movie" }
    var displayTitle: String { title ?? name ?? "Untitled" }
    var year: String { String((releaseDate ?? firstAirDate ?? "").prefix(4)) }
    var kind: String { isTV ? "TV SERIES" : "MOVIE" }
    var netflixBadgeLabel: String { isTV ? "S E R I E S" : "F I L M" }

    var posterURL: URL? {
        posterPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w500\($0)") }
    }

    var backdropURL: URL? {
        backdropPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w1280\($0)") }
    }

    var cardBackdropURL: URL? {
        backdropPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w780\($0)") } ?? posterURL
    }

    var matchScore: Int? {
        guard let rating = voteAverage, rating > 0 else { return nil }
        let raw = Int((rating * 10.2 + 12.0).rounded())
        return min(99, max(65, raw))
    }

    var formattedRating: String? {
        guard let rating = voteAverage, rating > 0 else { return nil }
        return String(format: "%.1f", rating)
    }

    enum CodingKeys: String, CodingKey {
        case id, title, name, overview, popularity
        case posterPath = "poster_path"
        case backdropPath = "backdrop_path"
        case voteAverage = "vote_average"
        case releaseDate = "release_date"
        case firstAirDate = "first_air_date"
        case mediaType = "media_type"
        case genreIds = "genre_ids"
        case originalLanguage = "original_language"
    }
}

struct MediaGenre: Identifiable, Codable, Hashable {
    let id: Int
    let name: String
}

// MARK: - Rich Detail Models (Logos, Cast, Seasons, Trailers, Recommendations)

struct MediaDetail: Decodable {
    let id: Int
    let title: String?
    let name: String?
    let overview: String?
    let tagline: String?
    let status: String?
    let runtime: Int?
    let episodeRunTime: [Int]?
    let numberOfSeasons: Int?
    let numberOfEpisodes: Int?
    let voteAverage: Double?
    let releaseDate: String?
    let firstAirDate: String?
    let backdropPath: String?
    let posterPath: String?
    let originalLanguage: String?
    let genres: [MediaGenre]?
    let seasons: [TVSeasonSummary]?
    let createdBy: [MediaCreator]?
    let images: MediaImageSet?
    let credits: MediaCredits?
    let videos: MediaVideoResults?
    let recommendations: MediaListResponse?
    let similar: MediaListResponse?

    var formattedRuntime: String? {
        if let mins = runtime, mins > 0 {
            let h = mins / 60
            let m = mins % 60
            return h > 0 ? "\(h)h \(m)m" : "\(m)m"
        }
        if let seasons = numberOfSeasons, seasons > 0 {
            return seasons == 1 ? "1 Season" : "\(seasons) Seasons"
        }
        return nil
    }

    var regularSeasons: [TVSeasonSummary] {
        let all = seasons ?? []
        let standard = all.filter { $0.seasonNumber > 0 }
        return standard.isEmpty ? all : standard
    }

    var bestLogoURL: URL? {
        images?.bestLogoURL
    }

    var directorOrCreator: String? {
        if let creators = createdBy, !creators.isEmpty {
            return creators.prefix(2).map(\.name).joined(separator: ", ")
        }
        let directors = credits?.crew.filter { $0.job == "Director" } ?? []
        if !directors.isEmpty {
            return directors.prefix(2).map(\.name).joined(separator: ", ")
        }
        return nil
    }

    var trailerURL: URL? {
        youtubeTrailers.first?.youtubeURL
    }

    var youtubeTrailers: [MediaVideo] {
        guard let list = videos?.results else { return [] }
        let yt = list.filter { $0.site.lowercased() == "youtube" }
        let sorted = yt.sorted { a, b in
            trailerPriority(a) > trailerPriority(b)
        }
        return Array(sorted.prefix(4))
    }

    private func trailerPriority(_ video: MediaVideo) -> Int {
        var score = (video.official ?? false) ? 10 : 0
        switch video.type {
        case "Trailer": score += 6
        case "Teaser": score += 4
        case "Clip": score += 2
        default: score += 1
        }
        return score
    }

    var formattedLanguage: String? {
        guard let code = originalLanguage, !code.isEmpty else { return nil }
        return Locale.current.localizedString(forLanguageCode: code)?.capitalized ?? code.uppercased()
    }

    var relatedItems: [MediaItem] {
        var seen = Set<Int>([id])
        let combined = (recommendations?.results ?? []) + (similar?.results ?? [])
        return combined.filter { item in
            guard item.mediaType != "person", item.backdropPath != nil || item.posterPath != nil else { return false }
            return seen.insert(item.id).inserted
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, title, name, overview, tagline, status, runtime, genres, seasons, images, credits, videos, recommendations, similar
        case episodeRunTime = "episode_run_time"
        case numberOfSeasons = "number_of_seasons"
        case numberOfEpisodes = "number_of_episodes"
        case voteAverage = "vote_average"
        case releaseDate = "release_date"
        case firstAirDate = "first_air_date"
        case backdropPath = "backdrop_path"
        case posterPath = "poster_path"
        case originalLanguage = "original_language"
        case createdBy = "created_by"
    }
}

struct TVSeasonSummary: Identifiable, Decodable, Hashable {
    let id: Int
    let name: String
    let seasonNumber: Int
    let episodeCount: Int?
    let airDate: String?
    let overview: String?
    let posterPath: String?

    enum CodingKeys: String, CodingKey {
        case id, name, overview
        case seasonNumber = "season_number"
        case episodeCount = "episode_count"
        case airDate = "air_date"
        case posterPath = "poster_path"
    }
}

struct TVSeasonDetail: Decodable {
    let id: Int?
    let name: String?
    let seasonNumber: Int?
    let episodes: [TVEpisode]

    enum CodingKeys: String, CodingKey {
        case id, name, episodes
        case seasonNumber = "season_number"
    }
}

struct TVEpisode: Identifiable, Decodable, Hashable {
    let id: Int
    let episodeNumber: Int
    let seasonNumber: Int
    let name: String
    let overview: String?
    let runtime: Int?
    let stillPath: String?
    let voteAverage: Double?
    let airDate: String?

    var stillURL: URL? {
        stillPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w500\($0)") }
    }

    var formattedRuntime: String? {
        guard let mins = runtime, mins > 0 else { return nil }
        return "\(mins)m"
    }

    enum CodingKeys: String, CodingKey {
        case id, name, overview, runtime
        case episodeNumber = "episode_number"
        case seasonNumber = "season_number"
        case stillPath = "still_path"
        case voteAverage = "vote_average"
        case airDate = "air_date"
    }
}

struct MediaImageSet: Decodable {
    let logos: [MediaImageAsset]?

    var bestLogoURL: URL? {
        guard let logos, !logos.isEmpty else { return nil }
        let pngs = logos.filter { !$0.filePath.lowercased().hasSuffix(".svg") }
        let candidates = pngs.isEmpty ? logos : pngs
        let preferred = candidates
            .sorted { a, b in
                let aScore = logoScore(a)
                let bScore = logoScore(b)
                return aScore > bScore
            }
            .first
        return preferred.flatMap { URL(string: "https://image.tmdb.org/t/p/w500\($0.filePath)") }
    }

    private func logoScore(_ asset: MediaImageAsset) -> Double {
        var score = asset.voteAverage ?? 0
        if asset.iso6391 == "en" { score += 10 }
        else if asset.iso6391 == "id" { score += 6 }
        else if asset.iso6391 == nil { score += 3 }
        let ratio = asset.aspectRatio ?? 2.0
        if ratio >= 1.35 && ratio <= 5.5 { score += 4 }
        return score
    }
}

struct MediaImageAsset: Decodable {
    let filePath: String
    let iso6391: String?
    let aspectRatio: Double?
    let voteAverage: Double?

    enum CodingKeys: String, CodingKey {
        case filePath = "file_path"
        case iso6391 = "iso_639_1"
        case aspectRatio = "aspect_ratio"
        case voteAverage = "vote_average"
    }
}

struct MediaCredits: Decodable {
    let cast: [CastMember]
    let crew: [CrewMember]
}

struct CastMember: Identifiable, Decodable, Hashable {
    let id: Int
    let name: String
    let character: String?
    let profilePath: String?

    var profileURL: URL? {
        profilePath.flatMap { URL(string: "https://image.tmdb.org/t/p/w185\($0)") }
    }

    enum CodingKeys: String, CodingKey {
        case id, name, character
        case profilePath = "profile_path"
    }
}

struct CrewMember: Identifiable, Decodable, Hashable {
    let id: Int
    let name: String
    let job: String?
}

struct MediaCreator: Identifiable, Decodable, Hashable {
    let id: Int
    let name: String
}

struct MediaVideoResults: Decodable {
    let results: [MediaVideo]
}

struct MediaVideo: Identifiable, Decodable {
    let id: String
    let key: String
    let name: String
    let site: String
    let type: String
    let official: Bool?

    var youtubeURL: URL? {
        URL(string: "https://www.youtube.com/watch?v=\(key)")
    }

    var thumbnailURL: URL? {
        URL(string: "https://img.youtube.com/vi/\(key)/hqdefault.jpg")
    }
}

struct MediaListResponse: Decodable {
    let results: [MediaItem]
}

private struct GenreResults: Decodable {
    let genres: [MediaGenre]
}

// MARK: - Playback & Persistence Models

struct PlaybackTarget: Identifiable, Hashable {
    let item: MediaItem
    let season: Int
    let episode: Int
    let episodeTitle: String?
    let totalEpisodesInSeason: Int?

    var id: String { "\(item.tmdbType)-\(item.id)-\(season)-\(episode)" }

    var vidfastURL: URL? {
        vidfastURL(host: "vidfast.vc")
    }

    func vidfastURL(host: String) -> URL? {
        if item.isTV {
            return URL(string: "https://\(host)/tv/\(item.id)/\(season)/\(episode)")
        }
        return URL(string: "https://\(host)/movie/\(item.id)")
    }

    var badgeText: String? {
        guard item.isTV else { return nil }
        if let episodeTitle, !episodeTitle.isEmpty {
            return "S\(season):E\(episode) · \(episodeTitle)"
        }
        return "Season \(season) · Episode \(episode)"
    }

    var hasNextEpisode: Bool {
        guard item.isTV, let total = totalEpisodesInSeason else { return false }
        return episode < total
    }

    var nextEpisodeTarget: PlaybackTarget? {
        guard hasNextEpisode else { return nil }
        return PlaybackTarget(
            item: item,
            season: season,
            episode: episode + 1,
            episodeTitle: nil,
            totalEpisodesInSeason: totalEpisodesInSeason
        )
    }
}

struct WatchProgress: Identifiable, Codable, Hashable {
    let item: MediaItem
    var season: Int
    var episode: Int
    var episodeTitle: String?
    var progress: Double
    var watchedSeconds: Double?
    var durationSeconds: Double?
    var lastWatched: Date

    var id: String { "\(item.tmdbType)-\(item.id)" }

    var subtitle: String {
        if item.isTV {
            if let episodeTitle, !episodeTitle.isEmpty {
                return "S\(season):E\(episode) · \(episodeTitle)"
            }
            return "S\(season):E\(episode)"
        }
        return item.year.isEmpty ? "Continue Watching" : "\(item.year) · Movie"
    }

    /// Compact subtitle matching the floating Continue Watching poster overlay ("· Movie" / "· S1:E2")
    var overlaySubtitle: String {
        if item.isTV {
            return "· S\(season):E\(episode)"
        }
        return "· Movie"
    }

    var playbackTarget: PlaybackTarget {
        PlaybackTarget(
            item: item,
            season: season,
            episode: episode,
            episodeTitle: episodeTitle,
            totalEpisodesInSeason: nil
        )
    }
}

// MARK: - Local Library & History Store

@MainActor
final class WatchLyStore: ObservableObject {
    @Published private(set) var myList: [MediaItem] = []
    @Published private(set) var continueWatching: [WatchProgress] = []
    @Published private(set) var likedKeys: Set<String> = []

    private let myListKey = "watchly.myList.v1"
    private let historyKey = "watchly.continueWatching.v1"
    private let likesKey = "watchly.likes.v1"

    init() {
        load()
    }

    func isLiked(_ item: MediaItem) -> Bool {
        likedKeys.contains("\(item.tmdbType)-\(item.id)")
    }

    func toggleLiked(_ item: MediaItem) {
        let key = "\(item.tmdbType)-\(item.id)"
        if likedKeys.contains(key) {
            likedKeys.remove(key)
        } else {
            likedKeys.insert(key)
        }
        UserDefaults.standard.set(Array(likedKeys), forKey: likesKey)
    }

    func isSaved(_ item: MediaItem) -> Bool {
        myList.contains { $0.id == item.id && $0.isTV == item.isTV }
    }

    func toggleSaved(_ item: MediaItem) {
        if let idx = myList.firstIndex(where: { $0.id == item.id && $0.isTV == item.isTV }) {
            myList.remove(at: idx)
        } else {
            myList.insert(item, at: 0)
        }
        saveMyList()
    }

    func recordWatch(
        _ target: PlaybackTarget,
        progress explicitProgress: Double? = nil,
        watchedSeconds: Double? = nil,
        durationSeconds: Double? = nil
    ) {
        let key = "\(target.item.tmdbType)-\(target.item.id)"
        let existing = continueWatching.first(where: { $0.id == key })
        let sameEpisode = existing?.season == target.season && existing?.episode == target.episode

        let computedProgress: Double
        if let explicitProgress, explicitProgress.isFinite, explicitProgress > 0 {
            computedProgress = min(0.96, max(0.06, explicitProgress))
        } else if let existing, sameEpisode {
            computedProgress = min(0.95, max(0.12, existing.progress))
        } else {
            computedProgress = 0.14
        }

        let entry = WatchProgress(
            item: target.item,
            season: target.season,
            episode: target.episode,
            episodeTitle: target.episodeTitle ?? (sameEpisode ? existing?.episodeTitle : nil),
            progress: computedProgress,
            watchedSeconds: watchedSeconds ?? (sameEpisode ? existing?.watchedSeconds : nil),
            durationSeconds: durationSeconds ?? (sameEpisode ? existing?.durationSeconds : nil),
            lastWatched: Date()
        )
        continueWatching.removeAll { $0.id == key }
        continueWatching.insert(entry, at: 0)
        if continueWatching.count > 20 {
            continueWatching = Array(continueWatching.prefix(20))
        }
        saveHistory()
    }

    func progressFor(_ item: MediaItem) -> WatchProgress? {
        let key = "\(item.tmdbType)-\(item.id)"
        return continueWatching.first { $0.id == key }
    }

    func removeFromContinueWatching(_ entry: WatchProgress) {
        continueWatching.removeAll { $0.id == entry.id }
        saveHistory()
    }

    func clearContinueWatching() {
        continueWatching.removeAll()
        saveHistory()
    }

    func clearMyList() {
        myList.removeAll()
        saveMyList()
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: myListKey),
           let decoded = try? JSONDecoder().decode([MediaItem].self, from: data) {
            myList = decoded
        }
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let decoded = try? JSONDecoder().decode([WatchProgress].self, from: data) {
            continueWatching = decoded
        }
        if let savedLikes = UserDefaults.standard.stringArray(forKey: likesKey) {
            likedKeys = Set(savedLikes)
        }
    }

    private func saveMyList() {
        if let data = try? JSONEncoder().encode(myList) {
            UserDefaults.standard.set(data, forKey: myListKey)
        }
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(continueWatching) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }
}

// MARK: - TMDB Service

@MainActor
final class TMDBService: ObservableObject {
    @Published var token: String {
        didSet { UserDefaults.standard.set(token, forKey: "tmdbReadAccessToken") }
    }

    private var logoCache: [String: URL?] = [:]

    init() {
        // Preserves existing key so previously entered TMDB tokens carry over seamlessly.
        token = UserDefaults.standard.string(forKey: "tmdbReadAccessToken") ?? ""
    }

    func list(_ path: String, page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/\(path)")!
        c.queryItems = [URLQueryItem(name: "page", value: String(page))]
        return try await request(c.url!)
    }

    func genres(for type: String) async throws -> [MediaGenre] {
        let data = try await authorizedData(URL(string: "https://api.themoviedb.org/3/genre/\(type)/list")!)
        return try JSONDecoder().decode(GenreResults.self, from: data).genres
    }

    func discover(_ type: String, genreId: Int, page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/discover/\(type)")!
        c.queryItems = [
            URLQueryItem(name: "with_genres", value: String(genreId)),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "include_adult", value: "false"),
            URLQueryItem(name: "page", value: String(page))
        ]
        return try await request(c.url!)
    }

    func indonesianMovies(page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/discover/movie")!
        c.queryItems = [
            URLQueryItem(name: "with_origin_country", value: "ID"),
            URLQueryItem(name: "with_original_language", value: "id"),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "include_adult", value: "false"),
            URLQueryItem(name: "page", value: String(page))
        ]
        return try await request(c.url!)
    }

    func indonesianSeries(page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/discover/tv")!
        c.queryItems = [
            URLQueryItem(name: "with_origin_country", value: "ID"),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "include_adult", value: "false"),
            URLQueryItem(name: "page", value: String(page))
        ]
        return try await request(c.url!)
    }

    func animeMovies(page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/discover/movie")!
        c.queryItems = [
            URLQueryItem(name: "with_genres", value: "16"),
            URLQueryItem(name: "with_original_language", value: "ja"),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "include_adult", value: "false"),
            URLQueryItem(name: "page", value: String(page))
        ]
        return try await request(c.url!)
    }

    func animeSeries(page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/discover/tv")!
        c.queryItems = [
            URLQueryItem(name: "with_genres", value: "16"),
            URLQueryItem(name: "with_original_language", value: "ja"),
            URLQueryItem(name: "sort_by", value: "popularity.desc"),
            URLQueryItem(name: "include_adult", value: "false"),
            URLQueryItem(name: "page", value: String(page))
        ]
        return try await request(c.url!)
    }

    func search(_ query: String) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/search/multi")!
        c.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "include_adult", value: "false")
        ]
        return try await request(c.url!).filter { $0.mediaType != "person" }
    }

    func details(for item: MediaItem) async throws -> MediaDetail {
        var c = URLComponents(string: "https://api.themoviedb.org/3/\(item.tmdbType)/\(item.id)")!
        c.queryItems = [
            URLQueryItem(name: "append_to_response", value: "images,credits,videos,recommendations,similar"),
            URLQueryItem(name: "include_image_language", value: "en,id,null")
        ]
        let data = try await authorizedData(c.url!)
        return try JSONDecoder().decode(MediaDetail.self, from: data)
    }

    func seasonDetail(tvId: Int, seasonNumber: Int) async throws -> TVSeasonDetail {
        let url = URL(string: "https://api.themoviedb.org/3/tv/\(tvId)/season/\(seasonNumber)")!
        let data = try await authorizedData(url)
        return try JSONDecoder().decode(TVSeasonDetail.self, from: data)
    }

    func logoURL(for item: MediaItem) async -> URL? {
        let key = "\(item.tmdbType)-\(item.id)"
        if let cached = logoCache[key] {
            return cached
        }
        var c = URLComponents(string: "https://api.themoviedb.org/3/\(item.tmdbType)/\(item.id)/images")!
        c.queryItems = [URLQueryItem(name: "include_image_language", value: "en,id,null")]
        guard let url = c.url,
              let data = try? await authorizedData(url),
              let imageSet = try? JSONDecoder().decode(MediaImageSet.self, from: data) else {
            logoCache[key] = nil
            return nil
        }
        let best = imageSet.bestLogoURL
        logoCache[key] = best
        return best
    }

    func validateToken(_ candidate: String) async throws {
        let clean = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            throw NSError(domain: "WatchLy", code: 401, userInfo: [NSLocalizedDescriptionKey: "Masukkan TMDB Read Access Token terlebih dahulu."])
        }
        var request = URLRequest(url: URL(string: "https://api.themoviedb.org/3/configuration")!)
        request.setValue("Bearer \(clean)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "accept")
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw NSError(domain: "WatchLy", code: status, userInfo: [
                NSLocalizedDescriptionKey: status == 401
                    ? "Token TMDB tidak valid. Pastikan memakai Read Access Token (v4)."
                    : "Gagal terhubung ke TMDB (HTTP \(status))."
            ])
        }
    }

    private func request(_ url: URL) async throws -> [MediaItem] {
        try await JSONDecoder().decode(MediaListResponse.self, from: authorizedData(url)).results
            .filter { $0.mediaType != "person" }
    }

    private func authorizedData(_ url: URL) async throws -> Data {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            throw NSError(domain: "WatchLy", code: 401, userInfo: [NSLocalizedDescriptionKey: "Tambahkan token TMDB di Pengaturan."])
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(clean)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw NSError(domain: "WatchLy", code: status, userInfo: [
                NSLocalizedDescriptionKey: status == 401
                    ? "Token TMDB tidak valid. Silakan periksa kembali di Pengaturan."
                    : "TMDB mengalami kendala (\(status))."
            ])
        }
        return data
    }
}
