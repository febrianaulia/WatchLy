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

struct WatchLyPlayerView: View {
    let initialTarget: PlaybackTarget
    let savedProgress: WatchProgress?
    let onProgressUpdate: (PlaybackTarget, Double?, Double?, Double?) -> Void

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

    init(
        target: PlaybackTarget,
        savedProgress: WatchProgress?,
        onProgressUpdate: @escaping (PlaybackTarget, Double?, Double?, Double?) -> Void
    ) {
        self.initialTarget = target
        // A saved position belongs to one episode
        let saved = savedProgress.flatMap { $0.season == target.season && $0.episode == target.episode ? $0 : nil }
        self.savedProgress = saved
        self.onProgressUpdate = onProgressUpdate
        self._currentTarget = State(initialValue: target)
        self._stream = State(initialValue: Stream(target: target, startAt: saved?.resumePoint))
    }

    private struct Stream {
        let target: PlaybackTarget
        let startAt: Double?
    }

    private var activeURL: URL? {
        stream.target.vidfastURL(host: selectedMirror.rawValue, startAt: stream.startAt)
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
                                stream = Stream(target: nextTarget, startAt: nil)
                            } else {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    isBooting = true
                                    currentTarget = nextTarget
                                    stream = Stream(target: nextTarget, startAt: nil)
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
        stream = Stream(target: currentTarget, startAt: reportedWatchedSeconds ?? stream.startAt)
        loadErrorMessage = nil
        isBooting = true
        reloadNonce += 1
        revealControlsTemporarily()
    }

    private func switchMirror(to mirror: VidfastMirror) {
        selectedMirror = mirror
        stream = Stream(target: currentTarget, startAt: reportedWatchedSeconds ?? stream.startAt)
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

// MARK: - Player Page

/// VidFast reports the playback position only to a page that holds it in a frame, so the stream is opened inside this one.
private enum VidfastPage {
    static let messageName = "watchlyPlayer"
    static let baseURL = URL(string: "https://localhost/")!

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

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onLoaded: onLoaded,
            onLoadFailed: onLoadFailed,
            onProgressSignal: onProgressSignal
        )
    }

    func makeUIView(context: Context) -> TouchObservingWebContainer {
        let config = WKWebViewConfiguration()
        // Keep player ephemeral so stream segments never accumulate in disk CacheStorage
        config.websiteDataStore = .nonPersistent()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true

        config.userContentController.add(context.coordinator, name: VidfastPage.messageName)

        // Keep native WebKit User-Agent and avoid extra gesture recognizers on WKWebView so HTML5 Play works cleanly
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .black

        let container = TouchObservingWebContainer(webView: webView)
        container.onTouch = onScreenInteraction

        context.coordinator.lastRequestedURL = url
        context.coordinator.lastReloadNonce = reloadNonce
        webView.loadHTMLString(VidfastPage.html(for: url), baseURL: VidfastPage.baseURL)
        return container
    }

    func updateUIView(_ container: TouchObservingWebContainer, context: Context) {
        container.onTouch = onScreenInteraction
        context.coordinator.onLoaded = onLoaded
        context.coordinator.onLoadFailed = onLoadFailed
        context.coordinator.onProgressSignal = onProgressSignal

        if context.coordinator.lastRequestedURL != url || context.coordinator.lastReloadNonce != reloadNonce {
            context.coordinator.lastRequestedURL = url
            context.coordinator.lastReloadNonce = reloadNonce
            container.webView.loadHTMLString(VidfastPage.html(for: url), baseURL: VidfastPage.baseURL)
        }
    }

    static func dismantleUIView(_ container: TouchObservingWebContainer, coordinator: Coordinator) {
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
        var lastRequestedURL: URL?
        var lastReloadNonce: Int = 0

        init(
            onLoaded: @escaping () -> Void,
            onLoadFailed: @escaping (String) -> Void,
            onProgressSignal: @escaping (Double, Double, Int?, Int?) -> Void
        ) {
            self.onLoaded = onLoaded
            self.onLoadFailed = onLoadFailed
            self.onProgressSignal = onProgressSignal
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
                self.onLoadFailed(message)
            }
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == VidfastPage.messageName, let dict = message.body as? [String: Any] else { return }
            if let state = dict["state"] as? String {
                DispatchQueue.main.async {
                    if state == "ready" {
                        self.onLoaded()
                    } else {
                        self.onLoadFailed("The player did not answer. Check your connection, or switch servers.")
                    }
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
