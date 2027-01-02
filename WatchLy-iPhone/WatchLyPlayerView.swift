import Network
import SwiftUI
import UIKit
import WebKit

private enum VidfastMirror: String, CaseIterable, Identifiable {
    case vc = "vidfast.vc"
    case pro = "vidfast.pro"
    case `in` = "vidfast.in"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .vc: return "Server 1 (vidfast.vc)"
        case .pro: return "Server 2 (vidfast.pro)"
        case .in: return "Server 3 (vidfast.in)"
        }
    }

    var nextMirror: VidfastMirror {
        switch self {
        case .vc: return .pro
        case .pro: return .in
        case .in: return .vc
        }
    }
}

/// Where the player keeps the subtitle settings of a title and a subtitle file added by hand.
struct WatchLySubtitleActions {
    let save: (MediaItem, String) -> Void
    let saveFile: (MediaItem, String) -> Void
    let loadFile: (MediaItem) async -> String?
}

struct WatchLyPlayerView: View {
    let initialTarget: PlaybackTarget
    let savedProgress: WatchProgress?
    let onProgressUpdate: (PlaybackTarget, Double?, Double?, Double?) -> Void
    let subtitleActions: WatchLySubtitleActions

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentTarget: PlaybackTarget
    // Kept apart from currentTarget: VidFast can move to the next episode by itself, and that must not reload the page
    @State private var stream: Stream
    @State private var selectedMirror: VidfastMirror = .vc
    @State private var reloadNonce = 0
    @State private var isBooting = true
    @State private var loadErrorMessage: String?
    @State private var controlsVisible = true
    @State private var hideControlsTask: Task<Void, Never>?
    @State private var sessionStart = Date()
    @State private var reportedProgress: Double?
    @State private var reportedWatchedSeconds: Double?
    @State private var reportedDurationSeconds: Double?
    @State private var subtitles: String?

    init(
        target: PlaybackTarget,
        savedProgress: WatchProgress?,
        subtitleActions: WatchLySubtitleActions,
        onProgressUpdate: @escaping (PlaybackTarget, Double?, Double?, Double?) -> Void
    ) {
        self.initialTarget = target
        // A saved position belongs to one episode
        let saved = savedProgress.flatMap { $0.season == target.season && $0.episode == target.episode ? $0 : nil }
        self.savedProgress = saved
        self.onProgressUpdate = onProgressUpdate
        self.subtitleActions = subtitleActions
        self._currentTarget = State(initialValue: target)
        self._subtitles = State(initialValue: savedProgress?.subtitles)
        self._stream = State(initialValue: Stream(target: target, startAt: saved?.resumePoint, subtitles: savedProgress?.subtitles))
    }

    private struct Stream {
        let target: PlaybackTarget
        let startAt: Double?
        let subtitles: String?
    }

    private var activeURL: URL? {
        stream.target.vidfastURL(host: selectedMirror.rawValue, startAt: stream.startAt, subtitles: stream.subtitles)
    }

    private var hudVisible: Bool {
        controlsVisible || loadErrorMessage != nil || activeURL == nil
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let url = activeURL {
                WatchLyWebView(
                    url: url,
                    reloadNonce: reloadNonce,
                    onLoaded: {
                        loadErrorMessage = nil
                        if reduceMotion {
                            isBooting = false
                        } else {
                            withAnimation(.easeOut(duration: 0.25)) {
                                isBooting = false
                            }
                        }
                        scheduleAutoHide()
                    },
                    onLoadFailed: { message in
                        hideControlsTask?.cancel()
                        isBooting = false
                        controlsVisible = true
                        loadErrorMessage = message
                    },
                    onScreenInteraction: {
                        revealControlsTemporarily()
                    },
                    onProgressSignal: { currentTime, duration, season, episode in
                        if let season, let episode, currentTarget.item.isTV,
                           (season != currentTarget.season || episode != currentTarget.episode) {
                            currentTarget = PlaybackTarget(
                                item: currentTarget.item,
                                season: season,
                                episode: episode,
                                episodeTitle: nil,
                                totalEpisodesInSeason: currentTarget.totalEpisodesInSeason
                            )
                        }
                        if duration > 30, currentTime >= 0 {
                            let ratio = min(0.96, max(0.05, currentTime / duration))
                            reportedProgress = ratio
                            reportedWatchedSeconds = currentTime
                            reportedDurationSeconds = duration
                            onProgressUpdate(currentTarget, ratio, currentTime, duration)
                        }
                    },
                    onSubtitles: { message in
                        let item = currentTarget.item
                        switch message {
                        case .settings(let changed):
                            subtitles = changed
                            subtitleActions.save(item, changed)
                        case .file(let file):
                            subtitleActions.saveFile(item, file)
                        case .request(let answer):
                            Task { answer(await subtitleActions.loadFile(item)) }
                        }
                    }
                )
                .ignoresSafeArea()
            } else {
                playerErrorPanel(message: "Could not build stream URL for \(currentTarget.item.displayTitle).")
            }

            if isBooting && loadErrorMessage == nil && activeURL != nil {
                ZStack {
                    Color.black.ignoresSafeArea()
                    VStack(spacing: 16) {
                        WatchLyBrandLockup(iconSize: 52, fontSize: 24)
                        ProgressView()
                            .tint(WatchLyTheme.textPrimary)
                        Text("Preparing \(currentTarget.item.displayTitle)...")
                            .watchLyFont(size: 14, weight: .medium, relativeTo: .subheadline)
                            .foregroundStyle(WatchLyTheme.textSecondary)
                    }
                }
                .transition(reduceMotion ? .identity : .opacity)
                .allowsHitTesting(false)
            }

            if let errorMessage = loadErrorMessage, activeURL != nil {
                playerErrorPanel(message: errorMessage)
            }

            ZStack(alignment: .top) {
                LinearGradient(
                    colors: [.black.opacity(0.85), .black.opacity(0.6), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 96)
                .ignoresSafeArea(edges: [.top, .horizontal])
                .allowsHitTesting(false)

                HStack(alignment: .center, spacing: 10) {
                    Button { closePlayer() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(currentTarget.item.displayTitle)
                                    .watchLyFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                                    .lineLimit(1)
                                if let badge = currentTarget.badgeText {
                                    Text(badge)
                                        .watchLyFont(size: 12, weight: .medium, relativeTo: .caption)
                                        .foregroundStyle(WatchLyTheme.textSecondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .padding(.trailing, 8)
                        .frame(minWidth: WatchLyTheme.minTapTarget, minHeight: WatchLyTheme.minTapTarget, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(WatchLyControlStyle())
                    .accessibilityLabel("Close player, playing \(currentTarget.item.displayTitle)")
                    .keyboardShortcut(.escape, modifiers: [])

                    Spacer(minLength: 8)

                    if let nextTarget = currentTarget.nextEpisodeTarget {
                        Button {
                            commitSessionProgress()
                            loadErrorMessage = nil
                            if reduceMotion {
                                isBooting = true
                                currentTarget = nextTarget
                                stream = Stream(target: nextTarget, startAt: nil, subtitles: subtitles)
                            } else {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    isBooting = true
                                    currentTarget = nextTarget
                                    stream = Stream(target: nextTarget, startAt: nil, subtitles: subtitles)
                                }
                            }
                            sessionStart = Date()
                            reportedProgress = nil
                            reportedWatchedSeconds = nil
                            reportedDurationSeconds = nil
                            onProgressUpdate(nextTarget, 0.12, nil, nil)
                            revealControlsTemporarily()
                        } label: {
                            HStack(spacing: 7) {
                                Text("Next Episode (E\(nextTarget.episode))")
                                    .watchLyFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                                Image(systemName: "forward.end.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .accessibilityHidden(true)
                            }
                            .foregroundStyle(WatchLyTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: WatchLyTheme.minTapTarget)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(WatchLyControlStyle())
                        .accessibilityLabel("Play next episode, Episode \(nextTarget.episode)")
                    }

                    Menu {
                        Section("Switch Server") {
                            ForEach(VidfastMirror.allCases) { mirror in
                                Button {
                                    switchMirror(to: mirror)
                                } label: {
                                    HStack {
                                        Text(mirror.label)
                                        if mirror == selectedMirror {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        }
                        Divider()
                        Button {
                            reloadStream()
                        } label: {
                            Label("Reload Stream", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "server.rack")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WatchLyTheme.textPrimary)
                            .frame(width: WatchLyTheme.minTapTarget, height: WatchLyTheme.minTapTarget)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Switch Server or Reload")
                }
                .padding(.horizontal, WatchLyTheme.isPhone ? 16 : 22)
                .padding(.top, WatchLyTheme.isPhone ? 8 : 12)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .opacity(hudVisible ? 1 : 0)
            .allowsHitTesting(hudVisible)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: hudVisible)
        }
        .statusBarHidden(true)
        .onAppear {
            sessionStart = Date()
            onProgressUpdate(currentTarget, max(0.12, savedProgress?.progress ?? 0), nil, nil)
            revealControlsTemporarily()
            WatchLyOrientationLock.lock(.landscape)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                WatchLyOrientationLock.lock(.landscape)
            }
        }
        .onDisappear {
            hideControlsTask?.cancel()
            commitSessionProgress()
            WatchLyOrientationLock.lock(.portrait)
        }
        .task(id: "\(stream.target.id)-\(selectedMirror.rawValue)-\(reloadNonce)") {
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if reduceMotion {
                    isBooting = false
                } else {
                    withAnimation(.easeOut(duration: 0.25)) {
                        isBooting = false
                    }
                }
            }
        }
    }

    private func playerErrorPanel(message: String) -> some View {
        let nextMirror = selectedMirror.nextMirror
        return ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 10) {
                Text("The stream did not load")
                    .watchLyFont(size: 22, weight: .semibold, relativeTo: .title2)
                    .foregroundStyle(WatchLyTheme.textPrimary)

                Text("\(selectedMirror.label): \(message)")
                    .watchLyFont(size: 15.5, relativeTo: .body)
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)

                // Side by side when both labels fit, stacked in a narrow window or at large text sizes
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { recoveryButtons(nextMirror: nextMirror) }
                    VStack(spacing: 10) { recoveryButtons(nextMirror: nextMirror) }
                }
                .padding(.top, 10)

                Button {
                    closePlayer()
                } label: {
                    Text("Close Player")
                        .watchLyFont(size: 15, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textMuted)
                        .padding(.horizontal, 16)
                        .frame(minHeight: WatchLyTheme.minTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
            }
            .padding(24)
        }
    }

    @ViewBuilder
    private func recoveryButtons(nextMirror: VidfastMirror) -> some View {
        WatchLyActionButton(title: "Reload Stream") { reloadStream() }
        WatchLyActionButton(title: "Switch to \(nextMirror.label)", isPrimary: false) {
            switchMirror(to: nextMirror)
        }
    }

    private func reloadStream() {
        stream = Stream(target: currentTarget, startAt: reportedWatchedSeconds ?? stream.startAt, subtitles: subtitles)
        loadErrorMessage = nil
        isBooting = true
        reloadNonce += 1
        revealControlsTemporarily()
    }

    private func switchMirror(to mirror: VidfastMirror) {
        selectedMirror = mirror
        stream = Stream(target: currentTarget, startAt: reportedWatchedSeconds ?? stream.startAt, subtitles: subtitles)
        loadErrorMessage = nil
        isBooting = true
        reloadNonce += 1
        revealControlsTemporarily()
    }

    private func closePlayer() {
        WatchLyOrientationLock.lock(.portrait)
        dismiss()
    }

    private func revealControlsTemporarily() {
        if reduceMotion {
            controlsVisible = true
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                controlsVisible = true
            }
        }
        scheduleAutoHide()
    }

    private func scheduleAutoHide() {
        hideControlsTask?.cancel()
        guard loadErrorMessage == nil, activeURL != nil else { return }
        hideControlsTask = Task {
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard loadErrorMessage == nil else { return }
                if reduceMotion {
                    controlsVisible = false
                } else {
                    withAnimation(.easeOut(duration: 0.25)) {
                        controlsVisible = false
                    }
                }
            }
        }
    }

    private func commitSessionProgress() {
        if let reportedProgress {
            onProgressUpdate(currentTarget, reportedProgress, reportedWatchedSeconds, reportedDurationSeconds)
            return
        }
        let elapsed = max(0, Date().timeIntervalSince(sessionStart))
        let assumedTotal: Double = currentTarget.item.isTV ? 2700 : 6300
        let added = elapsed / assumedTotal
        let base = max(0.12, savedProgress?.progress ?? 0)
        let finalProgress = min(0.95, max(base, base + added))
        // The bar may be an estimate, but a guessed time must never replace the position the player reported
        onProgressUpdate(currentTarget, finalProgress, nil, nil)
    }
}

// MARK: - Loading Ahead

/// Loads the stream behind an open title window, so most of VidFast's waiting is over when Play is pressed.
struct WatchLyStreamPreload: View {
    let target: PlaybackTarget
    let savedProgress: WatchProgress?
    @State private var url: URL?

    private var wanted: URL? {
        let saved = savedProgress.flatMap { $0.season == target.season && $0.episode == target.episode ? $0 : nil }
        return target.vidfastURL(host: VidfastMirror.vc.rawValue, startAt: saved?.resumePoint, subtitles: savedProgress?.subtitles)
    }

    var body: some View {
        ZStack {
            if let url {
                StreamPreloadHost(url: url).id(url)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: wanted) {
            url = nil
            // Windows opened and closed in passing should not reach VidFast
            try? await Task.sleep(for: .seconds(0.6))
            // A film left waiting can load over 200 MB, so mobile data, hotspots, and Low Data Mode are spared
            let network = await NWPathMonitor().first { _ in true }
            guard !Task.isCancelled, let network, !network.isExpensive, !network.isConstrained else { return }
            url = wanted
        }
    }
}

private struct StreamPreloadHost: UIViewRepresentable {
    let url: URL

    func makeCoordinator() -> WatchLyWebView.Coordinator {
        WatchLyWebView.Coordinator(onLoaded: {}, onLoadFailed: { _ in }, onProgressSignal: { _, _, _, _ in }, onSubtitles: { _ in })
    }

    func makeUIView(context: Context) -> UIView {
        let container = WatchLyWebView.makeContainer(url: url, coordinator: context.coordinator)
        let host = UIView()
        container.frame = host.bounds
        container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(container)
        StreamPreload.waiting = StreamPreload(url: url, container: container, coordinator: context.coordinator)
        return host
    }

    func updateUIView(_ host: UIView, context: Context) {}

    static func dismantleUIView(_ host: UIView, coordinator: WatchLyWebView.Coordinator) {
        // The player covers the screen a moment after the title window closes, and takes the page then
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard let waiting = StreamPreload.waiting, waiting.coordinator === coordinator else { return }
            StreamPreload.waiting = nil
            WatchLyWebView.tearDown(waiting.container)
        }
    }
}

@MainActor
private struct StreamPreload {
    static var waiting: StreamPreload?

    let url: URL
    let container: TouchObservingWebContainer
    let coordinator: WatchLyWebView.Coordinator
    let since = Date()

    /// Hands over the page for this address. Stream links expire, so a page that waited long is not used.
    static func take(_ url: URL) -> StreamPreload? {
        guard let ready = waiting, ready.url == url, !ready.coordinator.hasFailed,
              Date().timeIntervalSince(ready.since) < 600 else { return nil }
        waiting = nil
        return ready
    }
}

// MARK: - Player Page

/// VidFast reports the playback position only to a page that holds it in a frame, so the stream is opened inside this one.
private enum VidfastPage {
    static let messageName = "watchlyPlayer"
    static let baseURL = URL(string: "https://localhost/")!

    /// What subtitles.js sends from inside the video frame
    enum SubtitleMessage {
        case settings(String)
        case file(String)
        case request(answer: (String?) -> Void)
    }

    static func html(for url: URL) -> String {
        let source = url.absoluteString.replacingOccurrences(of: "&", with: "&amp;")
        return """
        <!DOCTYPE html>
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
        <style>html, body, iframe { display: block; width: 100%; height: 100%; margin: 0; border: 0; overflow: hidden; background: #000 }</style>
        <iframe title="Video player" allow="autoplay; fullscreen; encrypted-media; picture-in-picture" allowfullscreen src="\(source)"></iframe>
        <script>
        const frame = document.querySelector('iframe');
        const send = (report) => webkit.messageHandlers.\(messageName).postMessage(report);
        const silence = setTimeout(() => send({ state: 'silent' }), 20000);
        let hasAnswered = false;
        let lastSent = 0;
        addEventListener('message', ({ source, data }) => {
            if (source !== frame.contentWindow) return;
            try { if (typeof data === 'string') data = JSON.parse(data); } catch { return; }
            if (!data || typeof data !== 'object') return;
            if (data.watchlySubtitles) return send({ subtitles: String(data.watchlySubtitles) });
            if (data.watchlySubtitleFile) return send({ subtitleFile: String(data.watchlySubtitleFile) });
            if (data.watchlySubtitleRequest) return send({ subtitleRequest: true });
            if (!hasAnswered) {
                hasAnswered = true;
                clearTimeout(silence);
                send({ state: 'ready' });
            }
            const { event, currentTime, duration, season, episode } = data.data ?? data;
            // Before the first second the stream has not reached its starting point yet
            if (!(duration > 30) || !(currentTime >= 1)) return;
            if (Date.now() - lastSent < 4000 && event !== 'pause' && event !== 'seeked') return;
            lastSent = Date.now();
            send({ currentTime, duration, season: Number(season) || null, episode: Number(episode) || null });
        });
        </script>
        """
    }
}

private final class TouchObservingWebContainer: UIView {
    let webView: WKWebView
    var onTouch: (() -> Void)?
    private var lastTouchTime: CFTimeInterval = 0

    init(webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)
        backgroundColor = .black
        webView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if event?.type == .touches {
            let now = CACurrentMediaTime()
            if now - lastTouchTime > 0.3 {
                lastTouchTime = now
                DispatchQueue.main.async { [weak self] in
                    self?.onTouch?()
                }
            }
        }
        return super.hitTest(point, with: event)
    }
}

private struct WatchLyWebView: UIViewRepresentable {
    let url: URL
    let reloadNonce: Int
    let onLoaded: () -> Void
    let onLoadFailed: (String) -> Void
    let onScreenInteraction: () -> Void
    let onProgressSignal: (Double, Double, Int?, Int?) -> Void
    let onSubtitles: (VidfastPage.SubtitleMessage) -> Void

    func makeCoordinator() -> Coordinator {
        if let ready = StreamPreload.take(url) {
            ready.coordinator.preloaded = ready.container
            ready.coordinator.onLoaded = onLoaded
            ready.coordinator.onLoadFailed = onLoadFailed
            ready.coordinator.onProgressSignal = onProgressSignal
            ready.coordinator.onSubtitles = onSubtitles
            return ready.coordinator
        }
        return Coordinator(
            onLoaded: onLoaded,
            onLoadFailed: onLoadFailed,
            onProgressSignal: onProgressSignal,
            onSubtitles: onSubtitles
        )
    }

    func makeUIView(context: Context) -> TouchObservingWebContainer {
        let coordinator = context.coordinator
        let container: TouchObservingWebContainer
        if let preloaded = coordinator.preloaded {
            coordinator.preloaded = nil
            container = preloaded
            container.removeFromSuperview()
            if coordinator.hasAnswered {
                DispatchQueue.main.async { coordinator.onLoaded() }
            }
        } else {
            container = Self.makeContainer(url: url, coordinator: coordinator)
        }
        container.onTouch = onScreenInteraction
        coordinator.lastReloadNonce = reloadNonce
        return container
    }

    static func makeContainer(url: URL, coordinator: Coordinator) -> TouchObservingWebContainer {
        let config = WKWebViewConfiguration()
        // Keep player ephemeral so stream segments never accumulate in disk CacheStorage
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true

        config.userContentController.add(coordinator, name: VidfastPage.messageName)
        if let script = NSDataAsset(name: "SubtitleMemory").flatMap({ String(data: $0.data, encoding: .utf8) }) {
            config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }

        // Keep native WebKit User-Agent and avoid extra gesture recognizers on WKWebView so HTML5 Play works cleanly
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = coordinator
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .black

        let container = TouchObservingWebContainer(webView: webView)
        coordinator.lastRequestedURL = url
        webView.loadHTMLString(VidfastPage.html(for: url), baseURL: VidfastPage.baseURL)
        return container
    }

    func updateUIView(_ container: TouchObservingWebContainer, context: Context) {
        container.onTouch = onScreenInteraction
        context.coordinator.onLoaded = onLoaded
        context.coordinator.onLoadFailed = onLoadFailed
        context.coordinator.onProgressSignal = onProgressSignal
        context.coordinator.onSubtitles = onSubtitles

        if context.coordinator.lastRequestedURL != url || context.coordinator.lastReloadNonce != reloadNonce {
            context.coordinator.lastRequestedURL = url
            context.coordinator.lastReloadNonce = reloadNonce
            container.webView.loadHTMLString(VidfastPage.html(for: url), baseURL: VidfastPage.baseURL)
        }
    }

    static func dismantleUIView(_ container: TouchObservingWebContainer, coordinator: Coordinator) {
        tearDown(container)
    }

    static func tearDown(_ container: TouchObservingWebContainer) {
        container.webView.stopLoading()
        container.webView.loadHTMLString("", baseURL: nil)
        let dataStore = container.webView.configuration.websiteDataStore
        dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: VidfastPage.messageName)
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var onLoaded: () -> Void
        var onLoadFailed: (String) -> Void
        var onProgressSignal: (Double, Double, Int?, Int?) -> Void
        var onSubtitles: (VidfastPage.SubtitleMessage) -> Void
        var lastRequestedURL: URL?
        var lastReloadNonce: Int = 0
        var preloaded: TouchObservingWebContainer?
        private(set) var hasAnswered = false
        private(set) var hasFailed = false

        init(
            onLoaded: @escaping () -> Void,
            onLoadFailed: @escaping (String) -> Void,
            onProgressSignal: @escaping (Double, Double, Int?, Int?) -> Void,
            onSubtitles: @escaping (VidfastPage.SubtitleMessage) -> Void
        ) {
            self.onLoaded = onLoaded
            self.onLoadFailed = onLoadFailed
            self.onProgressSignal = onProgressSignal
            self.onSubtitles = onSubtitles
        }

        // Ads try to replace the page. Only the page the app wrote itself may load in the main frame.
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            let isOwnPage = navigationAction.request.url?.host == VidfastPage.baseURL.host || navigationAction.request.url?.scheme == "about"
            decisionHandler(!isMainFrame || isOwnPage ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleNavigationFailure(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleNavigationFailure(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            DispatchQueue.main.async {
                self.hasFailed = true
                self.onLoadFailed("The video player stopped unexpectedly. Reload the stream or switch servers.")
            }
        }

        private func handleNavigationFailure(_ error: Error) {
            let nsError = error as NSError
            // Ignore benign cancellations and policy-interrupted frame loads
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
            if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 { return }
            let message = error.localizedDescription.isEmpty
                ? "Could not load stream. Check your connection or switch servers."
                : error.localizedDescription
            DispatchQueue.main.async {
                self.hasFailed = true
                self.onLoadFailed(message)
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == VidfastPage.messageName, let dict = message.body as? [String: Any] else { return }
            if let state = dict["state"] as? String {
                DispatchQueue.main.async {
                    if state == "ready" {
                        self.hasAnswered = true
                        self.onLoaded()
                    } else {
                        self.hasFailed = true
                        self.onLoadFailed("The player did not answer. Check your connection, or switch servers.")
                    }
                }
                return
            }
            if let subtitles = dict["subtitles"] as? String {
                DispatchQueue.main.async { self.onSubtitles(.settings(subtitles)) }
                return
            }
            if let file = dict["subtitleFile"] as? String {
                DispatchQueue.main.async { self.onSubtitles(.file(file)) }
                return
            }
            if dict["subtitleRequest"] != nil {
                let webView = message.webView
                DispatchQueue.main.async {
                    self.onSubtitles(.request { file in
                        webView?.callAsyncJavaScript(
                            "frame.contentWindow.postMessage({ watchlySubtitleFile: file }, 'https://vidfast.vc')",
                            arguments: ["file": file ?? NSNull()], in: nil, in: .page
                        )
                    })
                }
                return
            }
            guard let ct = dict["currentTime"] as? Double,
                  let dur = dict["duration"] as? Double else { return }
            let season = dict["season"] as? Int
            let episode = dict["episode"] as? Int
            DispatchQueue.main.async {
                self.onProgressSignal(ct, dur, season, episode)
            }
        }
    }
}
