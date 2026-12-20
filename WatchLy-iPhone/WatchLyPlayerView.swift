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
}

struct WatchLyPlayerView: View {
    let initialTarget: PlaybackTarget
    let initialProgress: Double
    let onProgressUpdate: (PlaybackTarget, Double?, Double?, Double?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var currentTarget: PlaybackTarget
    @State private var selectedMirror: VidfastMirror = .vc
    @State private var reloadNonce = 0
    @State private var isBooting = true
    @State private var controlsVisible = true
    @State private var hideControlsTask: Task<Void, Never>?
    @State private var sessionStart = Date()
    @State private var reportedProgress: Double?
    @State private var reportedWatchedSeconds: Double?
    @State private var reportedDurationSeconds: Double?

    init(
        target: PlaybackTarget,
        initialProgress: Double = 0.12,
        onProgressUpdate: @escaping (PlaybackTarget, Double?, Double?, Double?) -> Void
    ) {
        self.initialTarget = target
        self.initialProgress = initialProgress
        self.onProgressUpdate = onProgressUpdate
        self._currentTarget = State(initialValue: target)
    }

    private var activeURL: URL? {
        currentTarget.vidfastURL(host: selectedMirror.rawValue)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let url = activeURL {
                WatchLyWebView(
                    url: url,
                    reloadNonce: reloadNonce,
                    onLoaded: {
                        withAnimation(.easeOut(duration: 0.35)) {
                            isBooting = false
                        }
                        scheduleAutoHide()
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
            }

            // Sleek WatchLy Boot Curtain (auto-fades quickly so it never blocks video)
            if isBooting {
                ZStack {
                    Color.black.opacity(0.92).ignoresSafeArea()
                    VStack(spacing: 18) {
                        WatchLyBrandLockup(iconSize: 56, fontSize: 28, showWordmark: true, showGlow: true)
                        ProgressView()
                            .tint(WatchLyTheme.netflixRed)
                            .scaleEffect(1.15)
                        Text("Preparing \(currentTarget.item.displayTitle)...")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }
                .transition(.opacity)
                .allowsHitTesting(false)
            }

            // Clean Auto-Hiding Borderless Top HUD (Pure Text Only, Respects Dynamic Island / Safe Area on iPhone)
            VStack {
                HStack(alignment: .center, spacing: 14) {
                    Button { closePlayer() } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 16, weight: .semibold))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(currentTarget.item.displayTitle)
                                    .font(.system(size: 15, weight: .semibold))
                                    .lineLimit(1)
                                if let badge = currentTarget.badgeText {
                                    Text(badge)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.76))
                                        .lineLimit(1)
                                }
                            }
                        }
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.92), radius: 6, y: 1)
                        .padding(.vertical, 6)
                        .padding(.trailing, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if let nextTarget = currentTarget.nextEpisodeTarget {
                        Button {
                            commitSessionProgress()
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isBooting = true
                                currentTarget = nextTarget
                                sessionStart = Date()
                                reportedProgress = nil
                                reportedWatchedSeconds = nil
                                reportedDurationSeconds = nil
                            }
                            onProgressUpdate(nextTarget, 0.12, nil, nil)
                            revealControlsTemporarily()
                        } label: {
                            HStack(spacing: 7) {
                                Text("Next Episode (E\(nextTarget.episode))")
                                    .font(.system(size: 13.5, weight: .semibold))
                                Image(systemName: "forward.end.fill")
                                    .font(.system(size: 12, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.9), radius: 6, y: 1)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    // Server Mirror & Reload Menu (helpful if one VidFast host fails on a network)
                    Menu {
                        Section("Switch Server") {
                            ForEach(VidfastMirror.allCases) { mirror in
                                Button {
                                    selectedMirror = mirror
                                    isBooting = true
                                    reloadNonce += 1
                                    revealControlsTemporarily()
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
                            isBooting = true
                            reloadNonce += 1
                            revealControlsTemporarily()
                        } label: {
                            Label("Reload Stream", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "server.rack")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.92), radius: 6, y: 1)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Switch Server or Reload")

                    Button { closePlayer() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.92), radius: 6, y: 1)
                            .frame(width: 36, height: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close Player")
                }
                .padding(.horizontal, WatchLyTheme.isPhone ? 18 : 22)
                .padding(.top, WatchLyTheme.isPhone ? 10 : 14)
                .opacity(controlsVisible ? 1 : 0)
                .allowsHitTesting(controlsVisible)
                .animation(.easeInOut(duration: 0.26), value: controlsVisible)

                Spacer()
            }
        }
        .statusBarHidden(true)
        .onAppear {
            sessionStart = Date()
            onProgressUpdate(currentTarget, max(0.12, initialProgress), nil, nil)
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
        .task(id: "\(currentTarget.id)-\(selectedMirror.rawValue)-\(reloadNonce)") {
            try? await Task.sleep(for: .seconds(2.4))
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.35)) {
                    isBooting = false
                }
            }
        }
    }

    private func closePlayer() {
        WatchLyOrientationLock.lock(.portrait)
        dismiss()
    }

    private func revealControlsTemporarily() {
        withAnimation(.easeOut(duration: 0.22)) {
            controlsVisible = true
        }
        scheduleAutoHide()
    }

    private func scheduleAutoHide() {
        hideControlsTask?.cancel()
        hideControlsTask = Task {
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.32)) {
                    controlsVisible = false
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
        let base = max(0.12, initialProgress)
        let finalProgress = min(0.95, max(base, base + added))
        onProgressUpdate(currentTarget, finalProgress, elapsed, assumedTotal)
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
    let onScreenInteraction: () -> Void
    let onProgressSignal: (Double, Double, Int?, Int?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onLoaded: onLoaded,
            onProgressSignal: onProgressSignal
        )
    }

    func makeUIView(context: Context) -> TouchObservingWebContainer {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true

        // Main-frame-only passive listener at documentEnd so embedded video iframes stay untouched
        let scriptSource = """
        (function() {
            var lastSent = 0;
            function emit(ct, dur, season, ep) {
                var now = Date.now();
                if (now - lastSent < 4000) return;
                lastSent = now;
                try {
                    window.webkit.messageHandlers.watchlyProgress.postMessage({
                        currentTime: Number(ct) || 0,
                        duration: Number(dur) || 0,
                        season: season ? Number(season) : null,
                        episode: ep ? Number(ep) : null
                    });
                } catch (e) {}
            }
            window.addEventListener('message', function(e) {
                try {
                    var payload = typeof e.data === 'string' ? JSON.parse(e.data) : e.data;
                    if (!payload || typeof payload !== 'object') return;
                    var data = payload.data || payload;
                    var ct = data.currentTime || (data.progress && data.progress.watched);
                    var dur = data.duration || (data.progress && data.progress.duration);
                    if (dur && dur > 30 && ct >= 0) {
                        emit(ct, dur, data.season || data.last_season_watched, data.episode || data.last_episode_watched);
                    }
                } catch (err) {}
            });
        })();
        """
        let userScript = WKUserScript(source: scriptSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        config.userContentController.addUserScript(userScript)
        config.userContentController.add(context.coordinator, name: "watchlyProgress")

        // Keep native iPadOS WebKit User-Agent & zero gesture recognizers on WKWebView so HTML5 Play works cleanly
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .black

        let container = TouchObservingWebContainer(webView: webView)
        container.onTouch = onScreenInteraction

        context.coordinator.lastRequestedURL = url
        context.coordinator.lastReloadNonce = reloadNonce
        webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 45))
        return container
    }

    func updateUIView(_ container: TouchObservingWebContainer, context: Context) {
        container.onTouch = onScreenInteraction
        if context.coordinator.lastRequestedURL != url || context.coordinator.lastReloadNonce != reloadNonce {
            context.coordinator.lastRequestedURL = url
            context.coordinator.lastReloadNonce = reloadNonce
            container.webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 45))
        }
    }

    static func dismantleUIView(_ container: TouchObservingWebContainer, coordinator: Coordinator) {
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: "watchlyProgress")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let onLoaded: () -> Void
        let onProgressSignal: (Double, Double, Int?, Int?) -> Void
        var lastRequestedURL: URL?
        var lastReloadNonce: Int = 0

        init(
            onLoaded: @escaping () -> Void,
            onProgressSignal: @escaping (Double, Double, Int?, Int?) -> Void
        ) {
            self.onLoaded = onLoaded
            self.onProgressSignal = onProgressSignal
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onLoaded()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "watchlyProgress",
                  let dict = message.body as? [String: Any],
                  let ct = dict["currentTime"] as? Double,
                  let dur = dict["duration"] as? Double else { return }
            let season = dict["season"] as? Int
            let episode = dict["episode"] as? Int
            DispatchQueue.main.async {
                self.onProgressSignal(ct, dur, season, episode)
            }
        }
    }
}
