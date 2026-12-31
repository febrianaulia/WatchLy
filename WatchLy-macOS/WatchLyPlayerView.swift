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

struct WatchLyPlayerView: View {
    let initialTarget: PlaybackTarget
    let initialProgress: Double
    let isFullScreen: Bool
    let onProgressUpdate: (PlaybackTarget, Double?, Double?, Double?) -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentTarget: PlaybackTarget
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
        initialProgress: Double = 0.12,
        isFullScreen: Bool = false,
        onProgressUpdate: @escaping (PlaybackTarget, Double?, Double?, Double?) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.initialTarget = target
        self.initialProgress = initialProgress
        self.isFullScreen = isFullScreen
        self.onProgressUpdate = onProgressUpdate
        self.onClose = onClose
        self._currentTarget = State(initialValue: target)
    }

    private var activeURL: URL? {
        currentTarget.vidfastURL(host: selectedMirror.rawValue)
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
                            } else {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    isBooting = true
                                    currentTarget = nextTarget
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
            onProgressUpdate(currentTarget, max(0.12, initialProgress), nil, nil)
            revealControlsTemporarily()
        }
        .onDisappear {
            hideControlsTask?.cancel()
            commitSessionProgress()
        }
        .task(id: "\(currentTarget.id)-\(selectedMirror.rawValue)-\(reloadNonce)") {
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
        loadErrorMessage = nil
        isBooting = true
        reloadNonce += 1
        revealControlsTemporarily()
    }

    private func switchMirror(to mirror: VidfastMirror) {
        selectedMirror = mirror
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
        let base = max(0.12, initialProgress)
        let finalProgress = min(0.95, max(base, base + added))
        onProgressUpdate(currentTarget, finalProgress, elapsed, assumedTotal)
    }
}

private final class PointerObservingWebContainer: NSView {
    let webView: WKWebView
    var onPointerActivity: (() -> Void)?
    private var eventMonitor: Any?
    private var lastActivityTime: CFTimeInterval = 0

    init(webView: WKWebView) {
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

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onLoaded: onLoaded,
            onLoadFailed: onLoadFailed,
            onRequestFullScreenChange: onRequestFullScreenChange,
            onProgressSignal: onProgressSignal
        )
    }

    func makeNSView(context: Context) -> PointerObservingWebContainer {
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

        let progressScriptSource = """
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
        let progressScript = WKUserScript(source: progressScriptSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        config.userContentController.addUserScript(progressScript)

        config.userContentController.add(context.coordinator, name: "watchlyProgress")
        config.userContentController.add(context.coordinator, name: "watchlyFullscreen")

        // Keep native macOS Safari WebKit User-Agent for desktop MSE/HLS compatibility
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.setValue(false, forKey: "drawsBackground")

        let container = PointerObservingWebContainer(webView: webView)
        container.onPointerActivity = onPointerInteraction

        context.coordinator.lastRequestedURL = url
        context.coordinator.lastReloadNonce = reloadNonce
        context.coordinator.lastFullScreenState = isWindowFullScreen
        webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 45))
        return container
    }

    func updateNSView(_ container: PointerObservingWebContainer, context: Context) {
        container.onPointerActivity = onPointerInteraction
        context.coordinator.onLoaded = onLoaded
        context.coordinator.onLoadFailed = onLoadFailed
        context.coordinator.onRequestFullScreenChange = onRequestFullScreenChange
        context.coordinator.onProgressSignal = onProgressSignal

        if context.coordinator.lastFullScreenState != isWindowFullScreen {
            context.coordinator.lastFullScreenState = isWindowFullScreen
            let flag = isWindowFullScreen ? "true" : "false"
            container.webView.evaluateJavaScript("window.__watchlySetNativeFS && window.__watchlySetNativeFS(\(flag));", completionHandler: nil)
        }

        if context.coordinator.lastRequestedURL != url || context.coordinator.lastReloadNonce != reloadNonce {
            context.coordinator.lastRequestedURL = url
            context.coordinator.lastReloadNonce = reloadNonce
            container.webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 45))
        }
    }

    static func dismantleNSView(_ container: PointerObservingWebContainer, coordinator: Coordinator) {
        container.tearDownMonitor()
        container.webView.stopLoading()
        container.webView.loadHTMLString("", baseURL: nil)
        let dataStore = container.webView.configuration.websiteDataStore
        dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast) {}
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: "watchlyProgress")
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: "watchlyFullscreen")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        var onLoaded: () -> Void
        var onLoadFailed: (String) -> Void
        var onRequestFullScreenChange: (Bool) -> Void
        var onProgressSignal: (Double, Double, Int?, Int?) -> Void
        var lastRequestedURL: URL?
        var lastReloadNonce: Int = 0
        var lastFullScreenState: Bool = false

        private let allowedMainHosts = ["vidfast.vc", "vidfast.pro", "vidfast.in", "vidfast.to", "vidfast.net"]

        init(
            onLoaded: @escaping () -> Void,
            onLoadFailed: @escaping (String) -> Void,
            onRequestFullScreenChange: @escaping (Bool) -> Void,
            onProgressSignal: @escaping (Double, Double, Int?, Int?) -> Void
        ) {
            self.onLoaded = onLoaded
            self.onLoadFailed = onLoadFailed
            self.onRequestFullScreenChange = onRequestFullScreenChange
            self.onProgressSignal = onProgressSignal
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let flag = lastFullScreenState ? "true" : "false"
            webView.evaluateJavaScript("window.__watchlySetNativeFS && window.__watchlySetNativeFS(\(flag));", completionHandler: nil)
            DispatchQueue.main.async {
                self.onLoaded()
            }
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
