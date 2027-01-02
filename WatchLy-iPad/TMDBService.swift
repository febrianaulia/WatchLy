import Foundation
import Combine
import Security
import WebKit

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
    /// Movie and series ids overlap on TMDB, so mixed lists need the type in the identity.
    var key: String { "\(tmdbType)-\(id)" }
    var displayTitle: String { title ?? name ?? "Untitled" }
    var year: String { String((releaseDate ?? firstAirDate ?? "").prefix(4)) }
    var kind: String { isTV ? "TV Series" : "Movie" }

    var premiereDate: Date? {
        guard let raw = releaseDate ?? firstAirDate, raw.count == 10 else { return nil }
        return try? Date(raw, strategy: .iso8601.year().month().day())
    }

    var posterURL: URL? {
        posterPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w500\($0)") }
    }

    var backdropURL: URL? {
        backdropPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w1280\($0)") }
    }

    var cardBackdropURL: URL? {
        backdropPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w780\($0)") } ?? posterURL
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

// MARK: - Detail Models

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
    let releaseDates: MovieReleaseDateResults?
    let contentRatings: TVContentRatingResults?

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

    /// Seasons for a multi-season show, episodes for a single season, runtime for a movie.
    var lengthLabel: String? {
        if let seasons = numberOfSeasons, seasons > 1 { return "\(seasons) Seasons" }
        if let episodes = numberOfEpisodes, episodes > 0 {
            return episodes == 1 ? "1 Episode" : "\(episodes) Episodes"
        }
        return formattedRuntime
    }

    var writers: String? {
        let names = credits?.crew
            .filter { ["Writer", "Screenplay", "Story"].contains($0.job ?? "") }
            .map(\.name) ?? []
        var seen = Set<String>()
        let unique = names.filter { seen.insert($0).inserted }
        return unique.isEmpty ? nil : unique.prefix(3).joined(separator: ", ")
    }

    /// Prefers US or ID age certification, falling back to the first non-empty rating.
    var certification: String? {
        if let results = releaseDates?.results {
            let preferredRegions = ["US", "ID", "GB"]
            for region in preferredRegions {
                if let entry = results.first(where: { $0.iso31661 == region }),
                   let cert = entry.releaseDates.first(where: { !$0.certification.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.certification {
                    return cert.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            for entry in results {
                if let cert = entry.releaseDates.first(where: { !$0.certification.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.certification {
                    return cert.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
        if let ratings = contentRatings?.results {
            let preferredRegions = ["US", "ID", "GB"]
            for region in preferredRegions {
                if let rating = ratings.first(where: { $0.iso31661 == region && !$0.rating.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.rating {
                    return rating.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            if let rating = ratings.first(where: { !$0.rating.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.rating {
                return rating.trimmingCharacters(in: .whitespacesAndNewlines)
            }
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
        case releaseDates = "release_dates"
        case contentRatings = "content_ratings"
    }
}

struct MovieReleaseDateResults: Decodable {
    let results: [MovieReleaseDateRegion]
}

struct MovieReleaseDateRegion: Decodable {
    let iso31661: String
    let releaseDates: [MovieReleaseDateEntry]

    enum CodingKeys: String, CodingKey {
        case iso31661 = "iso_3166_1"
        case releaseDates = "release_dates"
    }
}

struct MovieReleaseDateEntry: Decodable {
    let certification: String
}

struct TVContentRatingResults: Decodable {
    let results: [TVContentRatingEntry]
}

struct TVContentRatingEntry: Decodable {
    let iso31661: String
    let rating: String

    enum CodingKeys: String, CodingKey {
        case iso31661 = "iso_3166_1"
        case rating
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

/// What a 16:9 card shows: one image, plus a logo only when the image does not carry the title itself.
struct MediaCardArtwork: Equatable {
    let imageURL: URL?
    let logoURL: URL?
    let imageIncludesTitle: Bool
}

struct MediaImageSet: Decodable {
    let logos: [MediaImageAsset]?
    let backdrops: [MediaImageAsset]?
    let posters: [MediaImageAsset]?

    /// A poster without a printed title, for the portrait featured card that adds the logo itself.
    var textlessPosterURL: URL? {
        posters?
            .first { $0.iso6391 == nil }
            .flatMap { URL(string: "https://image.tmdb.org/t/p/w780\($0.filePath)") }
    }

    /// TMDB tags a backdrop with a language only when the image has text on it, which is how titled artwork is found.
    func titledBackdropURL(originalLanguage: String?) -> URL? {
        let languages = originalLanguage == "id" ? ["id", "en"] : ["en"]
        for language in languages {
            let match = backdrops?.first { asset in
                asset.iso6391 == language && (1.7...1.85).contains(asset.aspectRatio ?? 0)
            }
            if let match {
                return URL(string: "https://image.tmdb.org/t/p/w780\(match.filePath)")
            }
        }
        return nil
    }

    var bestLogoURL: URL? {
        guard let logos, !logos.isEmpty else { return nil }
        let strictPNGs = logos.filter { $0.filePath.lowercased().hasSuffix(".png") }
        let nonSVGs = logos.filter { !$0.filePath.lowercased().hasSuffix(".svg") }
        let candidates = !strictPNGs.isEmpty ? strictPNGs : (nonSVGs.isEmpty ? logos : nonSVGs)
        let preferred = candidates
            .sorted { a, b in
                logoScore(a) > logoScore(b)
            }
            .first
        return preferred.flatMap { URL(string: "https://image.tmdb.org/t/p/w500\($0.filePath)") }
    }

    private func logoScore(_ asset: MediaImageAsset) -> Double {
        var score = asset.voteAverage ?? 0
        if asset.iso6391 == "en" { score += 12 }
        else if asset.iso6391 == nil { score += 8 }
        else if asset.iso6391 == "id" { score += 4 }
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

    func vidfastURL(host: String, startAt: Double? = nil, subtitles: String? = nil) -> URL? {
        // The app's own bar names the title, so VidFast hides its copy and moves its corner buttons below that bar
        var options = "title=false&serverPickerOffsetY=48&chromecastOffsetY=48"
        if let startAt { options += "&startAt=\(Int(startAt))" }
        // Read by subtitles.js inside the page. The part after # never leaves the device.
        if let subtitles = subtitles?.addingPercentEncoding(withAllowedCharacters: .alphanumerics) { options += "#watchly=\(subtitles)" }
        if item.isTV {
            return URL(string: "https://\(host)/tv/\(item.id)/\(season)/\(episode)?\(options)")
        }
        return URL(string: "https://\(host)/movie/\(item.id)?\(options)")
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
    /// What subtitles.js reported for this title, passed back to it unchanged
    var subtitles: String?

    var id: String { "\(item.tmdbType)-\(item.id)" }

    /// Where to pick up again. Nil for the first seconds and for the credits, which both start over.
    var resumePoint: Double? {
        guard let watchedSeconds, watchedSeconds > 30 else { return nil }
        if let durationSeconds, watchedSeconds > durationSeconds * 0.95 { return nil }
        return watchedSeconds
    }

    /// Nil until the player has reported a real duration, so an estimate is never shown as watched time.
    var timeLabel: String? {
        guard let watchedSeconds, let durationSeconds, durationSeconds >= 60 else { return nil }
        let watched = Int(watchedSeconds / 60)
        let total = Int((durationSeconds / 60).rounded())
        return "\(min(watched, total)) of \(total)m"
    }

    var episodeLabel: String? {
        guard item.isTV else { return nil }
        if let episodeTitle, !episodeTitle.isEmpty {
            return "S\(season):E\(episode) \u{201C}\(episodeTitle)\u{201D}"
        }
        return "S\(season):E\(episode)"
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

private struct WatchLySyncMetadata: Codable {
    var progressRemovedAt: [String: Date] = [:]
    var myListUpdatedAt: [String: Date] = [:]
    var myListRemovedAt: [String: Date] = [:]
    var likedUpdatedAt: [String: Date] = [:]
    var likedRemovedAt: [String: Date] = [:]
}

@MainActor
final class WatchLyStore: ObservableObject {
    @Published private(set) var myList: [MediaItem] = []
    @Published private(set) var continueWatching: [WatchProgress] = []
    @Published private(set) var likedKeys: Set<String> = []

    var onLocalChange: (() -> Void)?

    private let myListKey = "watchly.myList.v1"
    private let historyKey = "watchly.continueWatching.v1"
    private let likesKey = "watchly.likes.v1"
    private let syncMetaKey = "watchly.syncMeta.v1"
    private var syncMeta = WatchLySyncMetadata()

    init() {
        load()
    }

    func isLiked(_ item: MediaItem) -> Bool {
        likedKeys.contains("\(item.tmdbType)-\(item.id)")
    }

    func toggleLiked(_ item: MediaItem) {
        let key = "\(item.tmdbType)-\(item.id)"
        let now = Date()
        if likedKeys.contains(key) {
            likedKeys.remove(key)
            syncMeta.likedRemovedAt[key] = now
            syncMeta.likedUpdatedAt.removeValue(forKey: key)
        } else {
            likedKeys.insert(key)
            syncMeta.likedUpdatedAt[key] = now
            syncMeta.likedRemovedAt.removeValue(forKey: key)
        }
        UserDefaults.standard.set(Array(likedKeys), forKey: likesKey)
        saveSyncMeta()
        onLocalChange?()
    }

    func isSaved(_ item: MediaItem) -> Bool {
        myList.contains { $0.id == item.id && $0.isTV == item.isTV }
    }

    func toggleSaved(_ item: MediaItem) {
        let key = "\(item.tmdbType)-\(item.id)"
        let now = Date()
        if let idx = myList.firstIndex(where: { $0.id == item.id && $0.isTV == item.isTV }) {
            myList.remove(at: idx)
            syncMeta.myListRemovedAt[key] = now
            syncMeta.myListUpdatedAt.removeValue(forKey: key)
        } else {
            myList.insert(item, at: 0)
            syncMeta.myListUpdatedAt[key] = now
            syncMeta.myListRemovedAt.removeValue(forKey: key)
        }
        saveMyList()
        saveSyncMeta()
        onLocalChange?()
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
            lastWatched: Date(),
            subtitles: existing?.subtitles
        )
        continueWatching.removeAll { $0.id == key }
        continueWatching.insert(entry, at: 0)
        syncMeta.progressRemovedAt.removeValue(forKey: key)
        if continueWatching.count > 20 {
            continueWatching = Array(continueWatching.prefix(20))
        }
        saveHistory()
        saveSyncMeta()
        onLocalChange?()
    }

    func recordSubtitles(_ subtitles: String, for item: MediaItem) {
        guard let index = continueWatching.firstIndex(where: { $0.id == item.key }) else { return }
        continueWatching[index].subtitles = subtitles
        continueWatching[index].lastWatched = Date()
        saveHistory()
        onLocalChange?()
    }

    // MARK: Subtitle files added by hand

    /// Titles whose file changed here and has not reached the account yet
    private(set) var pendingSubtitleFiles = Set(UserDefaults.standard.stringArray(forKey: "watchly.pendingSubtitleFiles.v1") ?? [])

    // shortcut: files of titles that fall out of the 20 in Continue Watching stay on disk; clean them up if that ever adds up
    private func subtitleFileURL(_ key: String) -> URL {
        URL.applicationSupportDirectory.appending(path: "WatchLy/Subtitles/\(key).json")
    }

    func subtitleFile(for key: String) -> String? {
        try? String(contentsOf: subtitleFileURL(key), encoding: .utf8)
    }

    /// Nil removes the file, here and with the next sync from the account.
    func recordSubtitleFile(_ file: String?, for key: String, isFromAccount: Bool = false) {
        let url = subtitleFileURL(key)
        if let file {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? file.write(to: url, atomically: true, encoding: .utf8)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
        guard !isFromAccount else { return }
        setPending(key, true)
        onLocalChange?()
    }

    func setPending(_ key: String, _ isPending: Bool) {
        if isPending { pendingSubtitleFiles.insert(key) } else { pendingSubtitleFiles.remove(key) }
        UserDefaults.standard.set(Array(pendingSubtitleFiles), forKey: "watchly.pendingSubtitleFiles.v1")
    }

    private func forgetSubtitleFile(of entry: WatchProgress) {
        if entry.subtitles?.contains("\"upload\"") == true { recordSubtitleFile(nil, for: entry.id) }
    }

    func progressFor(_ item: MediaItem) -> WatchProgress? {
        let key = "\(item.tmdbType)-\(item.id)"
        return continueWatching.first { $0.id == key }
    }

    func removeFromContinueWatching(_ entry: WatchProgress) {
        continueWatching.removeAll { $0.id == entry.id }
        syncMeta.progressRemovedAt[entry.id] = Date()
        forgetSubtitleFile(of: entry)
        saveHistory()
        saveSyncMeta()
        onLocalChange?()
    }

    func clearContinueWatching() {
        let now = Date()
        for entry in continueWatching {
            syncMeta.progressRemovedAt[entry.id] = now
            forgetSubtitleFile(of: entry)
        }
        continueWatching.removeAll()
        saveHistory()
        saveSyncMeta()
        onLocalChange?()
    }

    func clearMyList() {
        let now = Date()
        for item in myList {
            let key = "\(item.tmdbType)-\(item.id)"
            syncMeta.myListRemovedAt[key] = now
            syncMeta.myListUpdatedAt.removeValue(forKey: key)
        }
        myList.removeAll()
        saveMyList()
        saveSyncMeta()
        onLocalChange?()
    }

    /// Merges remote Continue Watching rows by lastWatched timestamp and returns local rows newer than remote.
    fileprivate func mergeCloudProgress(_ remoteRows: [WatchLyCloudProgressRow], userId: String) -> [WatchLyCloudProgressRow] {
        // Versions from before subtitle files took a file row for a removed title. Sent back, it would erase the file.
        syncMeta.progressRemovedAt = syncMeta.progressRemovedAt.filter { !$0.key.hasPrefix("subtitles:") }
        var remoteByKey: [String: WatchLyCloudProgressRow] = [:]
        for row in remoteRows {
            remoteByKey[row.mediaKey] = row
        }

        var localByKey: [String: WatchProgress] = [:]
        for entry in continueWatching {
            localByKey[entry.id] = entry
        }

        let allKeys = Set(remoteByKey.keys)
            .union(localByKey.keys)
            .union(syncMeta.progressRemovedAt.keys)

        var mergedActive: [WatchProgress] = []
        var rowsToPush: [WatchLyCloudProgressRow] = []

        for key in allKeys {
            let localEntry = localByKey[key]
            let localRemoved = syncMeta.progressRemovedAt[key]
            let localDate = localEntry?.lastWatched ?? localRemoved ?? .distantPast
            let localIsDeleted = localEntry == nil && localRemoved != nil

            let remote = remoteByKey[key]
            let remoteDate = remote?.parsedLastWatched ?? .distantPast

            if let remote, remoteDate > localDate.addingTimeInterval(0.5) {
                if remote.isDeleted {
                    syncMeta.progressRemovedAt[key] = remoteDate
                } else if let saved = remote.itemJson {
                    syncMeta.progressRemovedAt.removeValue(forKey: key)
                    mergedActive.append(
                        WatchProgress(
                            item: saved.item,
                            season: remote.season,
                            episode: remote.episode,
                            episodeTitle: remote.episodeTitle,
                            progress: remote.progress,
                            watchedSeconds: remote.watchedSeconds,
                            durationSeconds: remote.durationSeconds,
                            lastWatched: remoteDate,
                            subtitles: saved.subtitles
                        )
                    )
                }
            } else {
                if let localEntry {
                    mergedActive.append(localEntry)
                    if remote == nil || localDate > remoteDate.addingTimeInterval(0.5) {
                        rowsToPush.append(
                            WatchLyCloudProgressRow(
                                userId: userId,
                                mediaKey: key,
                                itemJson: WatchLyCloudProgressItem(item: localEntry.item, subtitles: localEntry.subtitles),
                                season: localEntry.season,
                                episode: localEntry.episode,
                                episodeTitle: localEntry.episodeTitle,
                                progress: localEntry.progress,
                                watchedSeconds: localEntry.watchedSeconds,
                                durationSeconds: localEntry.durationSeconds,
                                lastWatched: WatchLyCloudDate.format(localEntry.lastWatched),
                                isDeleted: false
                            )
                        )
                    }
                } else if localIsDeleted, let removedDate = localRemoved {
                    if remote == nil || remote?.isDeleted == false || removedDate > remoteDate.addingTimeInterval(0.5) {
                        rowsToPush.append(
                            WatchLyCloudProgressRow(
                                userId: userId,
                                mediaKey: key,
                                itemJson: nil,
                                season: 1,
                                episode: 1,
                                episodeTitle: nil,
                                progress: 0,
                                watchedSeconds: nil,
                                durationSeconds: nil,
                                lastWatched: WatchLyCloudDate.format(removedDate),
                                isDeleted: true
                            )
                        )
                    }
                }
            }
        }

        continueWatching = Array(
            mergedActive.sorted { $0.lastWatched > $1.lastWatched }.prefix(20)
        )
        saveHistory()
        saveSyncMeta()
        return rowsToPush
    }

    /// Merges remote My List and Likes by updatedAt timestamp and returns local rows newer than remote.
    fileprivate func mergeCloudLibrary(_ remoteRows: [WatchLyCloudLibraryRow], userId: String) -> [WatchLyCloudLibraryRow] {
        var remoteMyList: [String: WatchLyCloudLibraryRow] = [:]
        var remoteLikes: [String: WatchLyCloudLibraryRow] = [:]
        for row in remoteRows {
            if row.listType == "my_list" {
                remoteMyList[row.mediaKey] = row
            } else if row.listType == "liked" {
                remoteLikes[row.mediaKey] = row
            }
        }

        var localMyListByKey: [String: MediaItem] = [:]
        for item in myList {
            localMyListByKey["\(item.tmdbType)-\(item.id)"] = item
        }

        var rowsToPush: [WatchLyCloudLibraryRow] = []

        // Merge My List
        let allMyListKeys = Set(remoteMyList.keys)
            .union(localMyListByKey.keys)
            .union(syncMeta.myListRemovedAt.keys)
        var mergedListEntries: [(item: MediaItem, updated: Date)] = []

        for key in allMyListKeys {
            let localItem = localMyListByKey[key]
            let localUpdated = syncMeta.myListUpdatedAt[key]
            let localRemoved = syncMeta.myListRemovedAt[key]
            let localDate = localItem != nil ? (localUpdated ?? Date(timeIntervalSince1970: 1)) : (localRemoved ?? .distantPast)
            let remote = remoteMyList[key]
            let remoteDate = remote?.parsedUpdatedAt ?? .distantPast

            if let remote, remoteDate > localDate.addingTimeInterval(0.5) {
                if remote.isDeleted {
                    syncMeta.myListRemovedAt[key] = remoteDate
                    syncMeta.myListUpdatedAt.removeValue(forKey: key)
                } else if let item = remote.itemJson {
                    syncMeta.myListUpdatedAt[key] = remoteDate
                    syncMeta.myListRemovedAt.removeValue(forKey: key)
                    mergedListEntries.append((item, remoteDate))
                }
            } else if let localItem {
                let effectiveDate = localUpdated ?? Date()
                syncMeta.myListUpdatedAt[key] = effectiveDate
                mergedListEntries.append((localItem, effectiveDate))
                if remote == nil || remote?.isDeleted == true || effectiveDate > remoteDate.addingTimeInterval(0.5) {
                    rowsToPush.append(
                        WatchLyCloudLibraryRow(
                            userId: userId,
                            mediaKey: key,
                            listType: "my_list",
                            itemJson: localItem,
                            updatedAt: WatchLyCloudDate.format(effectiveDate),
                            isDeleted: false
                        )
                    )
                }
            } else if let removedDate = localRemoved {
                if remote == nil || remote?.isDeleted == false || removedDate > remoteDate.addingTimeInterval(0.5) {
                    rowsToPush.append(
                        WatchLyCloudLibraryRow(
                            userId: userId,
                            mediaKey: key,
                            listType: "my_list",
                            itemJson: nil,
                            updatedAt: WatchLyCloudDate.format(removedDate),
                            isDeleted: true
                        )
                    )
                }
            }
        }

        myList = mergedListEntries
            .sorted { $0.updated > $1.updated }
            .map(\.item)
        saveMyList()

        // Merge Likes
        let allLikeKeys = Set(remoteLikes.keys)
            .union(likedKeys)
            .union(syncMeta.likedRemovedAt.keys)
        var mergedLikes = Set<String>()

        for key in allLikeKeys {
            let isLocallyLiked = likedKeys.contains(key)
            let localUpdated = syncMeta.likedUpdatedAt[key]
            let localRemoved = syncMeta.likedRemovedAt[key]
            let localDate = isLocallyLiked ? (localUpdated ?? Date(timeIntervalSince1970: 1)) : (localRemoved ?? .distantPast)
            let remote = remoteLikes[key]
            let remoteDate = remote?.parsedUpdatedAt ?? .distantPast

            if let remote, remoteDate > localDate.addingTimeInterval(0.5) {
                if remote.isDeleted {
                    syncMeta.likedRemovedAt[key] = remoteDate
                    syncMeta.likedUpdatedAt.removeValue(forKey: key)
                } else {
                    syncMeta.likedUpdatedAt[key] = remoteDate
                    syncMeta.likedRemovedAt.removeValue(forKey: key)
                    mergedLikes.insert(key)
                }
            } else if isLocallyLiked {
                let effectiveDate = localUpdated ?? Date()
                syncMeta.likedUpdatedAt[key] = effectiveDate
                mergedLikes.insert(key)
                if remote == nil || remote?.isDeleted == true || effectiveDate > remoteDate.addingTimeInterval(0.5) {
                    rowsToPush.append(
                        WatchLyCloudLibraryRow(
                            userId: userId,
                            mediaKey: key,
                            listType: "liked",
                            itemJson: nil,
                            updatedAt: WatchLyCloudDate.format(effectiveDate),
                            isDeleted: false
                        )
                    )
                }
            } else if let removedDate = localRemoved {
                if remote == nil || remote?.isDeleted == false || removedDate > remoteDate.addingTimeInterval(0.5) {
                    rowsToPush.append(
                        WatchLyCloudLibraryRow(
                            userId: userId,
                            mediaKey: key,
                            listType: "liked",
                            itemJson: nil,
                            updatedAt: WatchLyCloudDate.format(removedDate),
                            isDeleted: true
                        )
                    )
                }
            }
        }

        likedKeys = mergedLikes
        UserDefaults.standard.set(Array(likedKeys), forKey: likesKey)
        saveSyncMeta()
        return rowsToPush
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
        if let metaData = UserDefaults.standard.data(forKey: syncMetaKey),
           let decodedMeta = try? JSONDecoder().decode(WatchLySyncMetadata.self, from: metaData) {
            syncMeta = decodedMeta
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

    private func saveSyncMeta() {
        if let data = try? JSONEncoder().encode(syncMeta) {
            UserDefaults.standard.set(data, forKey: syncMetaKey)
        }
    }
}

// MARK: - Apple Keychain Token Store

private enum WatchLyKeychainStore {
    private static let service = "app.watchly.tmdb"
    private static let tmdbAccount = "tmdbReadAccessToken"

    static func loadToken() -> String? {
        loadString(account: tmdbAccount)
    }

    @discardableResult
    static func saveToken(_ token: String) -> Bool {
        saveString(token, account: tmdbAccount)
    }

    static func deleteToken() {
        delete(account: tmdbAccount)
    }

    static func loadString(account: String) -> String? {
        guard let data = loadData(account: account) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func saveString(_ value: String, account: String) -> Bool {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            delete(account: account)
            return true
        }
        guard let data = clean.data(using: .utf8) else { return false }
        return saveData(data, account: account)
    }

    static func loadData(account: String) -> Data? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    @discardableResult
    static func saveData(_ data: Data, account: String) -> Bool {
        let baseQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]

        let attributesToUpdate: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }

        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData] = data
            addQuery[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }

        return false
    }

    static func delete(account: String) {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - TMDB Service

/// Keeps a full Home of cards from opening every artwork request at once.
actor WatchLyRequestGate {
    private var available: Int
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        available = limit
    }

    func enter() async {
        if available > 0 {
            available -= 1
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    func leave() {
        if waiters.isEmpty {
            available += 1
        } else {
            waiters.removeFirst().resume()
        }
    }
}

@MainActor
final class TMDBService: ObservableObject {
    private static let legacyDefaultsKey = "tmdbReadAccessToken"
    private static let tokenUpdatedAtKey = "watchly.tmdbTokenUpdatedAt.v1"

    @Published var token: String = "" {
        didSet {
            guard !isInitializing else { return }
            let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty {
                WatchLyKeychainStore.deleteToken()
                UserDefaults.standard.removeObject(forKey: Self.legacyDefaultsKey)
                isStoredInKeychain = false
            } else {
                let saved = WatchLyKeychainStore.saveToken(clean)
                isStoredInKeychain = saved
                if saved {
                    UserDefaults.standard.removeObject(forKey: Self.legacyDefaultsKey)
                }
            }
            if !suppressTimestampBump {
                let now = Date()
                tokenUpdatedAt = now
                UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Self.tokenUpdatedAtKey)
            }
        }
    }

    @Published private(set) var isStoredInKeychain: Bool = false
    private(set) var tokenUpdatedAt: Date = .distantPast

    private var isInitializing = true
    private var suppressTimestampBump = false
    private var logoCache: [String: URL?] = [:]
    private var artworkCache: [String: MediaCardArtwork] = [:]
    private var artworkTasks: [String: Task<MediaCardArtwork?, Never>] = [:]
    private var detailCache: [String: MediaDetail] = [:]
    private var detailCacheOrder: [String] = []
    private let artworkGate = WatchLyRequestGate(limit: 8)

    init() {
        let savedTimestamp = UserDefaults.standard.double(forKey: Self.tokenUpdatedAtKey)
        if savedTimestamp > 0 {
            tokenUpdatedAt = Date(timeIntervalSince1970: savedTimestamp)
        }

        let keychainToken = WatchLyKeychainStore.loadToken()?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let legacyToken = UserDefaults.standard.string(forKey: Self.legacyDefaultsKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        if !keychainToken.isEmpty {
            token = keychainToken
            isStoredInKeychain = true
            if tokenUpdatedAt == .distantPast {
                tokenUpdatedAt = Date(timeIntervalSince1970: 1)
            }
            if !legacyToken.isEmpty {
                UserDefaults.standard.removeObject(forKey: Self.legacyDefaultsKey)
            }
        } else if !legacyToken.isEmpty {
            // One-time automatic migration from legacy plaintext UserDefaults into Keychain
            let migrated = WatchLyKeychainStore.saveToken(legacyToken)
            token = legacyToken
            isStoredInKeychain = migrated
            if tokenUpdatedAt == .distantPast {
                tokenUpdatedAt = Date()
                UserDefaults.standard.set(tokenUpdatedAt.timeIntervalSince1970, forKey: Self.tokenUpdatedAtKey)
            }
            if migrated {
                UserDefaults.standard.removeObject(forKey: Self.legacyDefaultsKey)
            }
        } else {
            token = ""
            isStoredInKeychain = false
        }

        isInitializing = false
    }

    func applyRemoteToken(_ remoteToken: String, updatedAt: Date) {
        let clean = remoteToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        suppressTimestampBump = true
        token = clean
        tokenUpdatedAt = updatedAt
        UserDefaults.standard.set(updatedAt.timeIntervalSince1970, forKey: Self.tokenUpdatedAtKey)
        suppressTimestampBump = false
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

    func discover(_ type: String, filters: [String: String], page: Int = 1) async throws -> [MediaItem] {
        var c = URLComponents(string: "https://api.themoviedb.org/3/discover/\(type)")!
        c.queryItems = filters.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } + [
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

    func cachedDetails(for item: MediaItem) -> MediaDetail? {
        detailCache[item.key]
    }

    func details(for item: MediaItem) async throws -> MediaDetail {
        if let cached = detailCache[item.key] { return cached }
        let certificationField = item.isTV ? "content_ratings" : "release_dates"
        var c = URLComponents(string: "https://api.themoviedb.org/3/\(item.tmdbType)/\(item.id)")!
        c.queryItems = [
            URLQueryItem(name: "append_to_response", value: "images,credits,videos,recommendations,similar,\(certificationField)"),
            URLQueryItem(name: "include_image_language", value: "en,null")
        ]
        let data = try await authorizedData(c.url!)
        let decoded = try JSONDecoder().decode(MediaDetail.self, from: data)
        if let best = decoded.bestLogoURL {
            logoCache[item.key] = best
            Task.detached(priority: .utility) {
                await WatchLyImageCache.shared.preloadImage(for: best)
            }
        }
        rememberDetails(decoded, for: item.key)
        return decoded
    }

    private func rememberDetails(_ detail: MediaDetail, for key: String) {
        detailCache[key] = detail
        detailCacheOrder.removeAll { $0 == key }
        detailCacheOrder.append(key)
        if detailCacheOrder.count > 60 {
            detailCache[detailCacheOrder.removeFirst()] = nil
        }
    }

    func cachedCardArtwork(for item: MediaItem) -> MediaCardArtwork? {
        artworkCache[item.key]
    }

    /// Falls back to the plain backdrop when TMDB cannot be reached, without caching that result.
    func cardArtwork(for item: MediaItem) async -> MediaCardArtwork {
        let key = item.key
        if let cached = artworkCache[key] { return cached }

        let task = artworkTasks[key] ?? Task { [weak self] in
            await self?.fetchCardArtwork(for: item)
        }
        artworkTasks[key] = task
        let fetched = await task.value
        artworkTasks[key] = nil

        guard let fetched else {
            return MediaCardArtwork(imageURL: item.cardBackdropURL, logoURL: nil, imageIncludesTitle: false)
        }
        artworkCache[key] = fetched
        return fetched
    }

    private func fetchCardArtwork(for item: MediaItem) async -> MediaCardArtwork? {
        await artworkGate.enter()
        var c = URLComponents(string: "https://api.themoviedb.org/3/\(item.tmdbType)/\(item.id)/images")!
        c.queryItems = [URLQueryItem(name: "include_image_language", value: "en,id,null")]
        let data = try? await authorizedData(c.url!)
        await artworkGate.leave()

        guard let data, let images = try? JSONDecoder().decode(MediaImageSet.self, from: data) else { return nil }
        if let titled = images.titledBackdropURL(originalLanguage: item.originalLanguage) {
            return MediaCardArtwork(imageURL: titled, logoURL: nil, imageIncludesTitle: true)
        }
        return MediaCardArtwork(imageURL: item.cardBackdropURL, logoURL: images.bestLogoURL, imageIncludesTitle: false)
    }

    func seasonDetail(tvId: Int, seasonNumber: Int) async throws -> TVSeasonDetail {
        let url = URL(string: "https://api.themoviedb.org/3/tv/\(tvId)/season/\(seasonNumber)")!
        let data = try await authorizedData(url)
        return try JSONDecoder().decode(TVSeasonDetail.self, from: data)
    }

    func cachedLogoURL(for item: MediaItem) -> URL? {
        let key = "\(item.tmdbType)-\(item.id)"
        return logoCache[key] ?? nil
    }

    func validateToken(_ candidate: String) async throws {
        let clean = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            throw NSError(
                domain: "WatchLy",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "Enter your TMDB Read Access Token to continue."]
            )
        }
        var request = URLRequest(url: URL(string: "https://api.themoviedb.org/3/configuration")!)
        request.setValue("Bearer \(clean)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "accept")
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw NSError(domain: "WatchLy", code: status, userInfo: [
                NSLocalizedDescriptionKey: status == 401
                    ? "Invalid TMDB token. Make sure you are using a v4 Read Access Token."
                    : "Could not connect to TMDB (HTTP \(status)). Try again."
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
            throw NSError(
                domain: "WatchLy",
                code: 401,
                userInfo: [NSLocalizedDescriptionKey: "Add your TMDB Read Access Token in Settings."]
            )
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(clean)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw NSError(domain: "WatchLy", code: status, userInfo: [
                NSLocalizedDescriptionKey: status == 401
                    ? "Your TMDB token is invalid or expired. Update it in Settings."
                    : "TMDB request failed (HTTP \(status)). Try again."
            ])
        }
        return data
    }
}

// MARK: - Storage & Cache Hygiene

enum WatchLyStorageManager {
    private static let memoryCacheLimit = 32 * 1024 * 1024
    private static let diskCacheLimit = 50 * 1024 * 1024

    static func configureURLCache() {
        URLCache.shared = URLCache(
            memoryCapacity: memoryCacheLimit,
            diskCapacity: diskCacheLimit
        )
    }

    @MainActor
    static func purgeDefaultWebKitData() {
        let allTypes = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: allTypes, modifiedSince: .distantPast) {}
        Task.detached(priority: .utility) {
            removeOrphanedWebKitDirectory()
        }
    }

    static func formattedDiskCacheSize() async -> String {
        let bytes = await currentDiskCacheBytes()
        guard bytes > 0 else { return "0 KB on disk" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return "\(formatter.string(fromByteCount: bytes)) on disk"
    }

    static func currentDiskCacheBytes() async -> Int64 {
        await Task.detached(priority: .utility) {
            cacheDirectoriesToInspect().reduce(0) { $0 + directorySize(at: $1) }
        }.value
    }

    static func clearAllCaches() async {
        WatchLyImageCache.shared.clear()
        URLCache.shared.removeAllCachedResponses()
        await MainActor.run {
            let allTypes = WKWebsiteDataStore.allWebsiteDataTypes()
            WKWebsiteDataStore.default().removeData(ofTypes: allTypes, modifiedSince: .distantPast) {}
        }
        await Task.detached(priority: .utility) {
            let fm = FileManager.default
            for dir in cacheDirectoriesToInspect() {
                guard let entries = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
                for entry in entries {
                    try? fm.removeItem(at: entry)
                }
            }
            removeOrphanedWebKitDirectory()
        }.value
    }

    private static func cacheDirectoriesToInspect() -> [URL] {
        let fm = FileManager.default
        var candidates: [URL] = []
        if let cachesRoot = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            candidates.append(cachesRoot)
        }
        if let libraryRoot = fm.urls(for: .libraryDirectory, in: .userDomainMask).first {
            candidates.append(libraryRoot.appendingPathComponent("WebKit", isDirectory: true))
            candidates.append(libraryRoot.appendingPathComponent("HTTPStorages", isDirectory: true))
        }
        return candidates.filter { fm.fileExists(atPath: $0.path) }
    }

    private static func removeOrphanedWebKitDirectory() {
        let fm = FileManager.default
        guard let libraryRoot = fm.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
        let websiteData = libraryRoot.appendingPathComponent("WebKit/WebsiteData", isDirectory: true)
        if fm.fileExists(atPath: websiteData.path) {
            try? fm.removeItem(at: websiteData)
        }
    }

    private static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey]
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { continue }
            let size = values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0
            total += Int64(size)
        }
        return total
    }
}

// MARK: - Supabase Account & Cross-Device Sync

enum WatchLySupabaseConfig {
    static let defaultProjectURL = "https://jhpkyebrktpokbzcziuz.supabase.co"
    static let defaultAnonKey = "sb_publishable_Xxly8LIw87JfJZhJRw5I6w_bQoPRW4s"
}

enum WatchLyCloudDate {
    static func parse(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: string) {
            return date
        }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: string)
    }

    static func format(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}

struct WatchLyCloudSession: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    let userId: String
    let email: String
    let expiresAt: Date
}

enum WatchLySignUpOutcome: Equatable {
    case signedIn
    case confirmationRequired(String)
}

private struct SupabaseAuthResponse: Decodable {
    let accessToken: String?
    let refreshToken: String?
    let expiresIn: Double?
    let user: SupabaseAuthUser?
    let errorDescription: String?
    let msg: String?
    let message: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
        case user
        case errorDescription = "error_description"
        case msg
        case message
    }
}

private struct SupabaseAuthUser: Decodable {
    let id: String
    let email: String?
}

private struct SupabaseErrorPayload: Decodable {
    let errorDescription: String?
    let message: String?
    let msg: String?
    let hint: String?

    enum CodingKeys: String, CodingKey {
        case errorDescription = "error_description"
        case message
        case msg
        case hint
    }
}

private struct WatchLyCloudProfileRow: Codable {
    let userId: String
    let email: String?
    let tmdbToken: String?
    let updatedAt: String?

    var parsedUpdatedAt: Date? { WatchLyCloudDate.parse(updatedAt) }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case email
        case tmdbToken = "tmdb_token"
        case updatedAt = "updated_at"
    }
}

/// The subtitle settings travel inside item_json, so databases set up before they existed need no new column.
fileprivate struct WatchLyCloudProgressItem: Codable {
    let item: MediaItem
    let subtitles: String?

    enum CodingKeys: String, CodingKey {
        case subtitles = "watchly_subtitles"
    }

    init(item: MediaItem, subtitles: String?) {
        self.item = item
        self.subtitles = subtitles
    }

    init(from decoder: Decoder) throws {
        item = try MediaItem(from: decoder)
        subtitles = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(String.self, forKey: .subtitles)
    }

    func encode(to encoder: Encoder) throws {
        try item.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(subtitles, forKey: .subtitles)
    }
}

fileprivate struct WatchLyCloudProgressRow: Codable {
    let userId: String
    let mediaKey: String
    let itemJson: WatchLyCloudProgressItem?
    let season: Int
    let episode: Int
    let episodeTitle: String?
    let progress: Double
    let watchedSeconds: Double?
    let durationSeconds: Double?
    let lastWatched: String?
    let isDeleted: Bool

    var parsedLastWatched: Date? { WatchLyCloudDate.parse(lastWatched) }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case mediaKey = "media_key"
        case itemJson = "item_json"
        case season
        case episode
        case episodeTitle = "episode_title"
        case progress
        case watchedSeconds = "watched_seconds"
        case durationSeconds = "duration_seconds"
        case lastWatched = "last_watched"
        case isDeleted = "is_deleted"
    }
}

fileprivate extension WatchLyCloudProgressRow {
    /// A subtitle file is a row of its own, so it is not sent again with every saved position. Marked as deleted and
    /// with the file in a text column, it is ignored by WatchLy versions from before this existed and needs no new table.
    init(subtitleFile: String?, key: String, userId: String) {
        self.init(
            userId: userId,
            mediaKey: "subtitles:\(key)",
            itemJson: nil,
            season: 1,
            episode: 1,
            episodeTitle: subtitleFile,
            progress: 0,
            watchedSeconds: nil,
            durationSeconds: nil,
            lastWatched: WatchLyCloudDate.format(Date()),
            isDeleted: true
        )
    }
}

fileprivate struct WatchLyCloudLibraryRow: Codable {
    let userId: String
    let mediaKey: String
    let listType: String
    let itemJson: MediaItem?
    let updatedAt: String?
    let isDeleted: Bool

    var parsedUpdatedAt: Date? { WatchLyCloudDate.parse(updatedAt) }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case mediaKey = "media_key"
        case listType = "list_type"
        case itemJson = "item_json"
        case updatedAt = "updated_at"
        case isDeleted = "is_deleted"
    }
}

@MainActor
final class WatchLyCloudSyncService: ObservableObject {
    private static let sessionAccount = "supabaseSession.v1"
    private static let urlAccount = "supabaseProjectURL.v1"
    private static let anonKeyAccount = "supabaseAnonKey.v1"

    @Published var projectURL: String = ""
    @Published var anonKey: String = ""
    @Published private(set) var session: WatchLyCloudSession?
    @Published private(set) var isAuthenticating = false
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncedAt: Date?
    @Published private(set) var syncError: String?

    private var scheduledSyncTask: Task<Void, Never>?

    var hasCompileTimeDefaults: Bool {
        !WatchLySupabaseConfig.defaultProjectURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !WatchLySupabaseConfig.defaultAnonKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isSignedIn: Bool { session != nil }
    var signedInEmail: String? { session?.email }

    var cleanedBaseURL: URL? {
        let trimmed = projectURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty, let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    var cleanedAnonKey: String {
        anonKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isConfigured: Bool {
        cleanedBaseURL != nil && !cleanedAnonKey.isEmpty
    }

    init() {
        let storedURL = WatchLyKeychainStore.loadString(account: Self.urlAccount) ?? ""
        let storedKey = WatchLyKeychainStore.loadString(account: Self.anonKeyAccount) ?? ""
        projectURL = storedURL.isEmpty ? WatchLySupabaseConfig.defaultProjectURL : storedURL
        anonKey = storedKey.isEmpty ? WatchLySupabaseConfig.defaultAnonKey : storedKey

        if let data = WatchLyKeychainStore.loadData(account: Self.sessionAccount),
           let decoded = try? JSONDecoder().decode(WatchLyCloudSession.self, from: data) {
            session = decoded
        }
    }

    func saveServerConfig(url: String, key: String) {
        projectURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        anonKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        WatchLyKeychainStore.saveString(projectURL, account: Self.urlAccount)
        WatchLyKeychainStore.saveString(anonKey, account: Self.anonKeyAccount)
    }

    func signIn(email: String, password: String, tmdb: TMDBService, store: WatchLyStore) async throws {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            throw cloudError("Enter your email and password.")
        }
        guard let baseURL = cleanedBaseURL, !cleanedAnonKey.isEmpty else {
            throw cloudError("Configure your Supabase Project URL and Publishable Key in Server Setup.")
        }

        isAuthenticating = true
        syncError = nil
        defer { isAuthenticating = false }

        let endpoint = baseURL.appendingPathComponent("auth/v1/token")
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "grant_type", value: "password")]

        var req = URLRequest(url: components.url!)
        req.httpMethod = "POST"
        req.setValue(cleanedAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["email": cleanEmail, "password": password])

        let (data, response) = try await URLSession.shared.data(for: req)
        let http = response as? HTTPURLResponse
        let parsed = try? JSONDecoder().decode(SupabaseAuthResponse.self, from: data)

        guard let http, (200..<300).contains(http.statusCode),
              let accessToken = parsed?.accessToken,
              let refreshToken = parsed?.refreshToken,
              let user = parsed?.user else {
            let msg = extractErrorMessage(from: data, fallback: "Sign in failed. Check your email and password.")
            throw cloudError(msg)
        }

        let newSession = WatchLyCloudSession(
            accessToken: accessToken,
            refreshToken: refreshToken,
            userId: user.id,
            email: user.email ?? cleanEmail,
            expiresAt: Date().addingTimeInterval(parsed?.expiresIn ?? 3600)
        )
        persistSession(newSession)
        await syncAll(tmdb: tmdb, store: store)
    }

    func signUp(email: String, password: String, tmdb: TMDBService, store: WatchLyStore) async throws -> WatchLySignUpOutcome {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanEmail.isEmpty, password.count >= 6 else {
            throw cloudError("Enter a valid email and a password with at least 6 characters.")
        }
        guard let baseURL = cleanedBaseURL, !cleanedAnonKey.isEmpty else {
            throw cloudError("Configure your Supabase Project URL and Publishable Key in Server Setup.")
        }

        isAuthenticating = true
        syncError = nil
        defer { isAuthenticating = false }

        let endpoint = baseURL.appendingPathComponent("auth/v1/signup")
        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue(cleanedAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["email": cleanEmail, "password": password])

        let (data, response) = try await URLSession.shared.data(for: req)
        let http = response as? HTTPURLResponse
        guard let http, (200..<300).contains(http.statusCode) else {
            let msg = extractErrorMessage(from: data, fallback: "Could not create account. Try again.")
            throw cloudError(msg)
        }

        let parsed = try? JSONDecoder().decode(SupabaseAuthResponse.self, from: data)
        if let accessToken = parsed?.accessToken,
           let refreshToken = parsed?.refreshToken,
           let user = parsed?.user {
            let newSession = WatchLyCloudSession(
                accessToken: accessToken,
                refreshToken: refreshToken,
                userId: user.id,
                email: user.email ?? cleanEmail,
                expiresAt: Date().addingTimeInterval(parsed?.expiresIn ?? 3600)
            )
            persistSession(newSession)
            await syncAll(tmdb: tmdb, store: store)
            return .signedIn
        }

        return .confirmationRequired(cleanEmail)
    }

    func signOut() async {
        scheduledSyncTask?.cancel()
        if let current = session, let baseURL = cleanedBaseURL, !cleanedAnonKey.isEmpty {
            var req = URLRequest(url: baseURL.appendingPathComponent("auth/v1/logout"))
            req.httpMethod = "POST"
            req.setValue(cleanedAnonKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(current.accessToken)", forHTTPHeaderField: "Authorization")
            _ = try? await URLSession.shared.data(for: req)
        }
        session = nil
        lastSyncedAt = nil
        syncError = nil
        WatchLyKeychainStore.delete(account: Self.sessionAccount)
    }

    func scheduleSync(tmdb: TMDBService, store: WatchLyStore) {
        guard isSignedIn, isConfigured else { return }
        scheduledSyncTask?.cancel()
        scheduledSyncTask = Task {
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            await syncAll(tmdb: tmdb, store: store)
        }
    }

    func pushTMDBToken(_ token: String) async {
        guard let active = await validSession(), let baseURL = cleanedBaseURL else { return }
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }

        let row = WatchLyCloudProfileRow(
            userId: active.userId,
            email: active.email,
            tmdbToken: clean,
            updatedAt: WatchLyCloudDate.format(Date())
        )
        do {
            try await upsertRows([row], table: "watchly_profiles", onConflict: "user_id", baseURL: baseURL, accessToken: active.accessToken)
            lastSyncedAt = Date()
            syncError = nil
        } catch {
            syncError = error.localizedDescription
        }
    }

    /// The file added by hand for this title: from this device, or from the account if the settings name a newer one.
    func subtitleFile(for key: String, in store: WatchLyStore) async -> String? {
        struct Mark: Decodable {
            struct Upload: Decodable { let id: String }
            let id: String?
            let upload: Upload?
        }
        func mark(_ text: String?) -> Mark? { text.flatMap { try? JSONDecoder().decode(Mark.self, from: Data($0.utf8)) } }

        let wanted = mark(store.continueWatching.first { $0.id == key }?.subtitles)?.upload?.id
        let local = store.subtitleFile(for: key)
        if local != nil, mark(local)?.id == wanted { return local }
        guard let active = await validSession(), let baseURL = cleanedBaseURL,
              let rows: [WatchLyCloudProgressRow] = try? await fetchRows(
                table: "watchly_progress",
                query: "user_id=eq.\(active.userId)&media_key=eq.subtitles:\(key)&select=*",
                baseURL: baseURL,
                accessToken: active.accessToken
              ),
              let file = rows.first?.episodeTitle else { return nil }
        store.recordSubtitleFile(file, for: key, isFromAccount: true)
        return file
    }

    func syncAll(tmdb: TMDBService, store: WatchLyStore) async {
        guard isSignedIn, isConfigured, !isSyncing else { return }
        guard let baseURL = cleanedBaseURL else { return }
        guard let active = await validSession() else {
            syncError = "Session expired. Sign in again to sync."
            return
        }

        isSyncing = true
        syncError = nil
        defer { isSyncing = false }

        do {
            // 1. Sync linked TMDB Read Access Token
            let profiles: [WatchLyCloudProfileRow] = try await fetchRows(
                table: "watchly_profiles",
                query: "user_id=eq.\(active.userId)&select=user_id,email,tmdb_token,updated_at",
                baseURL: baseURL,
                accessToken: active.accessToken
            )

            let localToken = tmdb.token.trimmingCharacters(in: .whitespacesAndNewlines)
            let remoteProfile = profiles.first
            let remoteToken = remoteProfile?.tmdbToken?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let remoteDate = remoteProfile?.parsedUpdatedAt ?? .distantPast

            if !remoteToken.isEmpty && (localToken.isEmpty || remoteDate > tmdb.tokenUpdatedAt.addingTimeInterval(0.5)) {
                tmdb.applyRemoteToken(remoteToken, updatedAt: remoteDate == .distantPast ? Date() : remoteDate)
            } else if !localToken.isEmpty && (remoteToken.isEmpty || localToken != remoteToken) {
                let row = WatchLyCloudProfileRow(
                    userId: active.userId,
                    email: active.email,
                    tmdbToken: localToken,
                    updatedAt: WatchLyCloudDate.format(max(tmdb.tokenUpdatedAt, Date()))
                )
                try await upsertRows([row], table: "watchly_profiles", onConflict: "user_id", baseURL: baseURL, accessToken: active.accessToken)
            }

            // 2. Sync Continue Watching
            let remoteProgress: [WatchLyCloudProgressRow] = try await fetchRows(
                table: "watchly_progress",
                query: "user_id=eq.\(active.userId)&select=user_id,media_key,item_json,season,episode,episode_title,progress,watched_seconds,duration_seconds,last_watched,is_deleted&media_key=not.like.subtitles:*",
                baseURL: baseURL,
                accessToken: active.accessToken
            )
            let progressToPush = store.mergeCloudProgress(remoteProgress, userId: active.userId)
            if !progressToPush.isEmpty {
                try await upsertRows(
                    progressToPush,
                    table: "watchly_progress",
                    onConflict: "user_id,media_key",
                    baseURL: baseURL,
                    accessToken: active.accessToken
                )
            }

            // Subtitle files added by hand
            for key in store.pendingSubtitleFiles {
                let file = store.subtitleFile(for: key)
                try await upsertRows(
                    [WatchLyCloudProgressRow(subtitleFile: file, key: key, userId: active.userId)],
                    table: "watchly_progress",
                    onConflict: "user_id,media_key",
                    baseURL: baseURL,
                    accessToken: active.accessToken
                )
                if store.subtitleFile(for: key) == file { store.setPending(key, false) }
            }

            // 3. Sync My List & Likes
            let remoteLibrary: [WatchLyCloudLibraryRow] = try await fetchRows(
                table: "watchly_library",
                query: "user_id=eq.\(active.userId)&select=user_id,media_key,list_type,item_json,updated_at,is_deleted",
                baseURL: baseURL,
                accessToken: active.accessToken
            )
            let libraryToPush = store.mergeCloudLibrary(remoteLibrary, userId: active.userId)
            if !libraryToPush.isEmpty {
                try await upsertRows(
                    libraryToPush,
                    table: "watchly_library",
                    onConflict: "user_id,media_key,list_type",
                    baseURL: baseURL,
                    accessToken: active.accessToken
                )
            }

            lastSyncedAt = Date()
            syncError = nil
        } catch {
            syncError = error.localizedDescription
        }
    }

    private func validSession() async -> WatchLyCloudSession? {
        guard let current = session else { return nil }
        if current.expiresAt.timeIntervalSinceNow > 90 {
            return current
        }
        guard let baseURL = cleanedBaseURL, !cleanedAnonKey.isEmpty else { return current }

        let endpoint = baseURL.appendingPathComponent("auth/v1/token")
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "grant_type", value: "refresh_token")]

        var req = URLRequest(url: components.url!)
        req.httpMethod = "POST"
        req.setValue(cleanedAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["refresh_token": current.refreshToken])

        guard let (data, response) = try? await URLSession.shared.data(for: req),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let parsed = try? JSONDecoder().decode(SupabaseAuthResponse.self, from: data),
              let newAccess = parsed.accessToken,
              let newRefresh = parsed.refreshToken else {
            return nil
        }

        let refreshed = WatchLyCloudSession(
            accessToken: newAccess,
            refreshToken: newRefresh,
            userId: parsed.user?.id ?? current.userId,
            email: parsed.user?.email ?? current.email,
            expiresAt: Date().addingTimeInterval(parsed.expiresIn ?? 3600)
        )
        persistSession(refreshed)
        return refreshed
    }

    private func fetchRows<T: Decodable>(
        table: String,
        query: String,
        baseURL: URL,
        accessToken: String
    ) async throws -> [T] {
        guard let url = URL(string: "\(baseURL.absoluteString)/rest/v1/\(table)?\(query)") else {
            throw cloudError("Invalid Supabase URL.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue(cleanedAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let msg = extractErrorMessage(from: data, fallback: "Could not read \(table) from Supabase.")
            throw cloudError(msg)
        }
        return try JSONDecoder().decode([T].self, from: data)
    }

    private func upsertRows<T: Encodable>(
        _ rows: [T],
        table: String,
        onConflict: String,
        baseURL: URL,
        accessToken: String
    ) async throws {
        guard let url = URL(string: "\(baseURL.absoluteString)/rest/v1/\(table)?on_conflict=\(onConflict)") else {
            throw cloudError("Invalid Supabase URL.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(cleanedAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
        req.httpBody = try JSONEncoder().encode(rows)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let msg = extractErrorMessage(from: data, fallback: "Could not sync \(table) to Supabase.")
            throw cloudError(msg)
        }
    }

    private func persistSession(_ newSession: WatchLyCloudSession) {
        session = newSession
        if let encoded = try? JSONEncoder().encode(newSession) {
            WatchLyKeychainStore.saveData(encoded, account: Self.sessionAccount)
        }
    }

    private func extractErrorMessage(from data: Data, fallback: String) -> String {
        if let err = try? JSONDecoder().decode(SupabaseErrorPayload.self, from: data) {
            if let text = err.errorDescription ?? err.message ?? err.msg, !text.isEmpty {
                return text
            }
        }
        return fallback
    }

    private func cloudError(_ message: String) -> NSError {
        NSError(domain: "WatchLyCloudSync", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
