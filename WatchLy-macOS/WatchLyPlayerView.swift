import Network
import SwiftUI
import AppKit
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
    let isFullScreen: Bool
    let onProgressUpdate: (PlaybackTarget, Double?, Double?, Double?) -> Void
    let subtitleActions: WatchLySubtitleActions
    let onClose: () -> Void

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
        isFullScreen: Bool = false,
        onProgressUpdate: @escaping (PlaybackTarget, Double?, Double?, Double?) -> Void,
        subtitleActions: WatchLySubtitleActions,
        onClose: @escaping () -> Void
    ) {
        self.initialTarget = target
        // A saved position belongs to one episode
        let saved = savedProgress.flatMap { $0.season == target.season && $0.episode == target.episode ? $0 : nil }
        self.savedProgress = saved
        self.isFullScreen = isFullScreen
        self.onProgressUpdate = onProgressUpdate
        self.subtitleActions = subtitleActions
        self.onClose = onClose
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
                WatchLyMacWebView(
                    url: url,
                    reloadNonce: reloadNonce,
                    isWindowFullScreen: isFullScreen,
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
                    onPointerInteraction: {
                        revealControlsTemporarily()
                    },
                    onRequestFullScreenChange: { shouldEnter in
                        DispatchQueue.main.async {
                            guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) else { return }
                            let currentlyFS = window.styleMask.contains(.fullScreen)
                            if shouldEnter != currentlyFS {
                                window.toggleFullScreen(nil)
                            }
                        }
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
                    colors: [.black.opacity(0.9), .black.opacity(0.55), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 96)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)

                HStack(alignment: .center, spacing: 12) {
                    Button(action: onClose) {
                        HStack(spacing: 7) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .semibold))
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
                        .padding(.vertical, 6)
                        .padding(.horizontal, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(WatchLyControlStyle())
                    .accessibilityLabel("Close player, playing \(currentTarget.item.displayTitle)")
                    // Escape leaves full screen first, then the player
                    .keyboardShortcut(isFullScreen ? nil : KeyboardShortcut(.escape, modifiers: []))
                    .help(isFullScreen ? "Close Player" : "Close Player (Esc)")

                    Spacer()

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
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(WatchLyControlStyle())
                        .accessibilityLabel("Play next episode, Episode \(nextTarget.episode)")
                    }

                    Button {
                        let window = NSApp.keyWindow ?? NSApp.windows.first { $0.isVisible }
                        window?.toggleFullScreen(nil)
                        revealControlsTemporarily()
                    } label: {
                        Image(systemName: isFullScreen
                            ? "arrow.down.right.and.arrow.up.left"
                            : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WatchLyTheme.textPrimary)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(WatchLyControlStyle())
                    .accessibilityLabel(isFullScreen ? "Exit Full Screen" : "Enter Full Screen")
                    .keyboardShortcut(isFullScreen ? KeyboardShortcut(.escape, modifiers: []) : nil)
                    .help(isFullScreen ? "Exit Full Screen (Esc)" : "Enter Full Screen")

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
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(WatchLyTheme.textPrimary)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                    .tint(WatchLyTheme.textPrimary)
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .watchLyPointerCursor()
                    .accessibilityLabel("Switch Server or Reload")
                    .help("Switch Server or Reload")
                }
                .padding(.horizontal, 24)
                .frame(height: 52)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .opacity(hudVisible ? 1 : 0)
            .allowsHitTesting(hudVisible)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: hudVisible)
        }
        .onAppear {
            sessionStart = Date()
            onProgressUpdate(currentTarget, max(0.12, savedProgress?.progress ?? 0), nil, nil)
            revealControlsTemporarily()
        }
        .onDisappear {
            hideControlsTask?.cancel()
            commitSessionProgress()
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
                    .watchLyFont(size: 24, weight: .semibold, relativeTo: .title2)
                    .foregroundStyle(WatchLyTheme.textPrimary)

                Text("\(selectedMirror.label): \(message)")
                    .watchLyFont(size: 15, relativeTo: .body)
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)

                HStack(spacing: 10) {
                    WatchLyActionButton(title: "Reload Stream", height: 40) { reloadStream() }
                    WatchLyActionButton(title: "Switch to \(nextMirror.label)", isPrimary: false, height: 40) {
                        switchMirror(to: nextMirror)
                    }
                }
                .padding(.top, 12)

                Button(action: onClose) {
                    Text("Close Player")
                        .watchLyFont(size: 14, weight: .medium, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textMuted)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
            }
            .padding(24)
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

private struct StreamPreloadHost: NSViewRepresentable {
    let url: URL

    func makeCoordinator() -> WatchLyMacWebView.Coordinator {
        WatchLyMacWebView.Coordinator(onLoaded: {}, onLoadFailed: { _ in }, onRequestFullScreenChange: { _ in }, onProgressSignal: { _, _, _, _ in }, onSubtitles: { _ in })
    }

    func makeNSView(context: Context) -> NSView {
        let container = WatchLyMacWebView.makeContainer(url: url, coordinator: context.coordinator)
        container.webView.takesKeys = false
        let host = NSView()
        container.frame = host.bounds
        container.autoresizingMask = [.width, .height]
        host.addSubview(container)
        StreamPreload.waiting = StreamPreload(url: url, container: container, coordinator: context.coordinator)
        return host
    }

    func updateNSView(_ host: NSView, context: Context) {}

    static func dismantleNSView(_ host: NSView, coordinator: WatchLyMacWebView.Coordinator) {
        // Play closes the title window and opens the player in one step; the player gets its chance to take the page first
        DispatchQueue.main.async {
            guard let waiting = StreamPreload.waiting, waiting.coordinator === coordinator else { return }
            StreamPreload.waiting = nil
            WatchLyMacWebView.tearDown(waiting.container)
        }
    }
}

@MainActor
private struct StreamPreload {
    static var waiting: StreamPreload?

    let url: URL
    let container: PointerObservingWebContainer
    let coordinator: WatchLyMacWebView.Coordinator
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

/// A page that loads ahead stays out of the Tab order until it is the player.
private final class PlayerWebView: WKWebView {
    var takesKeys = true
    override var acceptsFirstResponder: Bool { takesKeys && super.acceptsFirstResponder }
}

private final class PointerObservingWebContainer: NSView {
    let webView: PlayerWebView
    var onPointerActivity: (() -> Void)?
    private var eventMonitor: Any?
    private var lastActivityTime: CFTimeInterval = 0

    init(webView: PlayerWebView) {
        self.webView = webView
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        webView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        installPassiveMonitor()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func installPassiveMonitor() {
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown]) { [weak self] event in
            guard let self, let window = self.window, event.window === window else { return event }
            let now = CACurrentMediaTime()
            if now - self.lastActivityTime > 0.35 {
                self.lastActivityTime = now
                DispatchQueue.main.async { [weak self] in
                    self?.onPointerActivity?()
                }
            }
            return event
        }
    }

    // Keys reach the player first and come back here even after it used them. Passed on, macOS would answer
    // every pause or skip with its alert sound.
    override func keyDown(with event: NSEvent) {}

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if webView.takesKeys { window?.makeFirstResponder(webView) }
    }

    func tearDownMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    deinit {
        tearDownMonitor()
    }
}

private struct WatchLyMacWebView: NSViewRepresentable {
    let url: URL
    let reloadNonce: Int
    let isWindowFullScreen: Bool
    let onLoaded: () -> Void
    let onLoadFailed: (String) -> Void
    let onPointerInteraction: () -> Void
    let onRequestFullScreenChange: (Bool) -> Void
    let onProgressSignal: (Double, Double, Int?, Int?) -> Void
    let onSubtitles: (VidfastPage.SubtitleMessage) -> Void

    func makeCoordinator() -> Coordinator {
        if let ready = StreamPreload.take(url) {
            ready.coordinator.preloaded = ready.container
            ready.coordinator.onLoaded = onLoaded
            ready.coordinator.onLoadFailed = onLoadFailed
            ready.coordinator.onRequestFullScreenChange = onRequestFullScreenChange
            ready.coordinator.onProgressSignal = onProgressSignal
            ready.coordinator.onSubtitles = onSubtitles
            return ready.coordinator
        }
        return Coordinator(
            onLoaded: onLoaded,
            onLoadFailed: onLoadFailed,
            onRequestFullScreenChange: onRequestFullScreenChange,
            onProgressSignal: onProgressSignal,
            onSubtitles: onSubtitles
        )
    }

    func makeNSView(context: Context) -> PointerObservingWebContainer {
        let coordinator = context.coordinator
        let container: PointerObservingWebContainer
        if let preloaded = coordinator.preloaded {
            coordinator.preloaded = nil
            container = preloaded
            container.removeFromSuperview()
            container.webView.takesKeys = true
            if coordinator.hasAnswered {
                DispatchQueue.main.async { coordinator.onLoaded() }
            }
        } else {
            container = Self.makeContainer(url: url, coordinator: coordinator)
        }
        container.onPointerActivity = onPointerInteraction
        coordinator.lastReloadNonce = reloadNonce
        return container
    }

    static func makeContainer(url: URL, coordinator: Coordinator) -> PointerObservingWebContainer {
        let config = WKWebViewConfiguration()
        // Keep player ephemeral so stream segments never accumulate in disk CacheStorage
        config.websiteDataStore = .nonPersistent()
        config.mediaTypesRequiringUserActionForPlayback = []
        // Route fullscreen to native NSWindow fullscreen so subtitle/audio menus do not exit fullscreen
        config.preferences.isElementFullscreenEnabled = false

        let fullscreenBridgeSource = """
        (function() {
            if (window.__watchlyFSBridgeInstalled) return;
            window.__watchlyFSBridgeInstalled = true;
            window.__watchlyIsNativeFS = false;

            function notifyNative(action) {
                try {
                    window.webkit.messageHandlers.watchlyFullscreen.postMessage(action);
                } catch (e) {}
            }

            function emitFSChange() {
                try {
                    document.dispatchEvent(new Event('fullscreenchange', { bubbles: true }));
                    document.dispatchEvent(new Event('webkitfullscreenchange', { bubbles: true }));
                } catch (e) {}
            }

            window.__watchlySetNativeFS = function(flag) {
                window.__watchlyIsNativeFS = !!flag;
                emitFSChange();
                try {
                    for (var i = 0; i < window.frames.length; i++) {
                        window.frames[i].postMessage({ __watchlyNativeFS: !!flag }, '*');
                    }
                } catch (e) {}
            };

            window.addEventListener('message', function(ev) {
                if (ev && ev.data && typeof ev.data === 'object' && '__watchlyNativeFS' in ev.data) {
                    window.__watchlySetNativeFS(ev.data.__watchlyNativeFS);
                }
            });

            try {
                Object.defineProperty(Document.prototype, 'fullscreenEnabled', {
                    configurable: true,
                    get: function() { return true; }
                });
                Object.defineProperty(Document.prototype, 'webkitFullscreenEnabled', {
                    configurable: true,
                    get: function() { return true; }
                });
                Object.defineProperty(Document.prototype, 'fullscreenElement', {
                    configurable: true,
                    get: function() { return window.__watchlyIsNativeFS ? (document.body || document.documentElement) : null; }
                });
                Object.defineProperty(Document.prototype, 'webkitFullscreenElement', {
                    configurable: true,
                    get: function() { return window.__watchlyIsNativeFS ? (document.body || document.documentElement) : null; }
                });
                Object.defineProperty(Document.prototype, 'webkitIsFullScreen', {
                    configurable: true,
                    get: function() { return !!window.__watchlyIsNativeFS; }
                });
            } catch (e) {}

            function enterFS() {
                notifyNative('enter');
                return Promise.resolve();
            }

            function exitFS() {
                notifyNative('exit');
                return Promise.resolve();
            }

            try {
                Element.prototype.requestFullscreen = enterFS;
                Element.prototype.webkitRequestFullscreen = enterFS;
                Element.prototype.webkitRequestFullScreen = enterFS;
                if (typeof HTMLVideoElement !== 'undefined') {
                    HTMLVideoElement.prototype.webkitEnterFullscreen = enterFS;
                    HTMLVideoElement.prototype.webkitEnterFullScreen = enterFS;
                    HTMLVideoElement.prototype.webkitExitFullscreen = exitFS;
                }
                Document.prototype.exitFullscreen = exitFS;
                Document.prototype.webkitExitFullscreen = exitFS;
                Document.prototype.webkitCancelFullScreen = exitFS;
            } catch (e) {}
        })();
        """
        let fsScript = WKUserScript(source: fullscreenBridgeSource, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        config.userContentController.addUserScript(fsScript)

        config.userContentController.add(coordinator, name: VidfastPage.messageName)
        if let script = NSDataAsset(name: "SubtitleMemory").flatMap({ String(data: $0.data, encoding: .utf8) }) {
            config.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        }
        config.userContentController.add(coordinator, name: "watchlyFullscreen")

        // Keep native macOS Safari WebKit User-Agent for desktop MSE/HLS compatibility
        let webView = PlayerWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.setValue(false, forKey: "drawsBackground")

        let container = PointerObservingWebContainer(webView: webView)
        coordinator.lastRequestedURL = url
        webView.loadHTMLString(VidfastPage.html(for: url), baseURL: VidfastPage.baseURL)
        return container
    }

    func updateNSView(_ container: PointerObservingWebContainer, context: Context) {
        container.onPointerActivity = onPointerInteraction
        context.coordinator.onLoaded = onLoaded
        context.coordinator.onLoadFailed = onLoadFailed
        context.coordinator.onRequestFullScreenChange = onRequestFullScreenChange
        context.coordinator.onProgressSignal = onProgressSignal
        context.coordinator.onSubtitles = onSubtitles

        if context.coordinator.lastFullScreenState != isWindowFullScreen {
            context.coordinator.lastFullScreenState = isWindowFullScreen
            let flag = isWindowFullScreen ? "true" : "false"
            container.webView.evaluateJavaScript("window.__watchlySetNativeFS && window.__watchlySetNativeFS(\(flag));", completionHandler: nil)
        }

        if context.coordinator.lastRequestedURL != url || context.coordinator.lastReloadNonce != reloadNonce {
            context.coordinator.lastRequestedURL = url
            context.coordinator.lastReloadNonce = reloadNonce
            container.webView.loadHTMLString(VidfastPage.html(for: url), baseURL: VidfastPage.baseURL)
        }
    }

    static func dismantleNSView(_ container: PointerObservingWebContainer, coordinator: Coordinator) {
        tearDown(container)
    }

    static func tearDown(_ container: PointerObservingWebContainer) {
        container.tearDownMonitor()
        // Blanking the page is not enough if the view outlives the player, and Picture in Picture has its own window
        container.webView.pauseAllMediaPlayback()
        container.webView.closeAllMediaPresentations()
        container.webView.stopLoading()
        container.webView.loadHTMLString("", baseURL: nil)
        let dataStore = container.webView.configuration.websiteDataStore
        dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: VidfastPage.messageName)
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: "watchlyFullscreen")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var onLoaded: () -> Void
        var onLoadFailed: (String) -> Void
        var onRequestFullScreenChange: (Bool) -> Void
        var onProgressSignal: (Double, Double, Int?, Int?) -> Void
        var onSubtitles: (VidfastPage.SubtitleMessage) -> Void
        var lastRequestedURL: URL?
        var lastReloadNonce: Int = 0
        var lastFullScreenState: Bool = false
        var preloaded: PointerObservingWebContainer?
        private(set) var hasAnswered = false
        private(set) var hasFailed = false

        private let allowedMainHosts = [VidfastPage.baseURL.host ?? "localhost"]

        init(
            onLoaded: @escaping () -> Void,
            onLoadFailed: @escaping (String) -> Void,
            onRequestFullScreenChange: @escaping (Bool) -> Void,
            onProgressSignal: @escaping (Double, Double, Int?, Int?) -> Void,
            onSubtitles: @escaping (VidfastPage.SubtitleMessage) -> Void
        ) {
            self.onLoaded = onLoaded
            self.onLoadFailed = onLoadFailed
            self.onRequestFullScreenChange = onRequestFullScreenChange
            self.onProgressSignal = onProgressSignal
            self.onSubtitles = onSubtitles
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let flag = lastFullScreenState ? "true" : "false"
            webView.evaluateJavaScript("window.__watchlySetNativeFS && window.__watchlySetNativeFS(\(flag));", completionHandler: nil)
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
            // Ignore benign cancellations and blocked off-domain ad redirects
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
            if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 { return }
            if let failingURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL,
               let host = failingURL.host?.lowercased(),
               !allowedMainHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") }) {
                return
            }
            let message = error.localizedDescription.isEmpty
                ? "Could not load stream. Check your connection or switch servers."
                : error.localizedDescription
            DispatchQueue.main.async {
                self.hasFailed = true
                self.onLoadFailed(message)
            }
        }

        // Block off-domain top-level ad redirects while allowing video and subtitle subframes
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let targetFrame = navigationAction.targetFrame, targetFrame.isMainFrame else {
                decisionHandler(.allow)
                return
            }
            if let host = navigationAction.request.url?.host?.lowercased() {
                let isAllowed = allowedMainHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") })
                decisionHandler(isAllowed ? .allow : .cancel)
                return
            }
            decisionHandler(.allow)
        }

        // Block ad popups so subtitle controls never steal focus or exit fullscreen
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            nil
        }

        // Support custom subtitle file selection (.srt/.vtt) inside the player
        func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
            let panel = NSOpenPanel()
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = parameters.allowsMultipleSelection
            panel.begin { response in
                completionHandler(response == .OK ? panel.urls : nil)
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "watchlyFullscreen", let action = message.body as? String {
                DispatchQueue.main.async {
                    if action == "enter" {
                        self.onRequestFullScreenChange(true)
                    } else if action == "exit" {
                        self.onRequestFullScreenChange(false)
                    }
                }
                return
            }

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
