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
}

struct WatchLyPlayerView: View {
    let initialTarget: PlaybackTarget
    let initialProgress: Double
    let isFullScreen: Bool
    let onProgressUpdate: (PlaybackTarget, Double?, Double?, Double?) -> Void
    let onClose: () -> Void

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

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let url = activeURL {
                WatchLyMacWebView(
                    url: url,
                    reloadNonce: reloadNonce,
                    isWindowFullScreen: isFullScreen,
                    onLoaded: {
                        withAnimation(.easeOut(duration: 0.35)) {
                            isBooting = false
                        }
                        scheduleAutoHide()
                    },
                    onPointerInteraction: {
                        revealControlsTemporarily()
                    },
                    onRequestFullScreenChange: { shouldEnter in
                        DispatchQueue.main.async {
                            guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) else { return }
                            let currentlyFS = window.styleMask.contains(.fullScreen)
                            if shouldEnter && !currentlyFS {
                                WatchLyMacWindowConfigurator.detachToolbar(from: window)
                                window.toggleFullScreen(nil)
                            } else if !shouldEnter && currentlyFS {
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

            // Clean Auto-Hiding Borderless Top HUD (Pure Text Only, Aligned with 52pt Traffic Lights)
            VStack {
                ZStack {
                    WatchLyWindowDragSurface()

                    HStack(alignment: .center, spacing: 14) {
                        Button(action: onClose) {
                            HStack(spacing: 7) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 15, weight: .semibold))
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

                        // Native macOS Window Full Screen Toggle
                        Button {
                            if let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) {
                                if !window.styleMask.contains(.fullScreen) {
                                    WatchLyMacWindowConfigurator.detachToolbar(from: window)
                                }
                                window.toggleFullScreen(nil)
                            }
                            revealControlsTemporarily()
                        } label: {
                            Image(systemName: isFullScreen
                                ? "arrow.down.right.and.arrow.up.left"
                                : "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.92), radius: 6, y: 1)
                                .frame(width: 34, height: 34)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(isFullScreen ? "Exit Full Screen" : "Enter Full Screen")

                        // Server Mirror & Reload Menu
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
                                .font(.system(size: 15.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.92), radius: 6, y: 1)
                                .frame(width: 34, height: 34)
                                .contentShape(Rectangle())
                        }
                        .tint(.white)
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("Switch Server or Reload")

                        Button {
                            if isFullScreen {
                                NSApp.keyWindow?.toggleFullScreen(nil)
                            } else {
                                onClose()
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 16.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.92), radius: 6, y: 1)
                                .frame(width: 34, height: 34)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.escape, modifiers: [])
                        .help(isFullScreen ? "Exit Full Screen (Esc)" : "Close Player (Esc)")
                    }
                    .padding(.leading, isFullScreen ? 24 : 96)
                    .padding(.trailing, 24)
                }
                .frame(height: 52)
                .opacity(controlsVisible ? 1 : 0)
                .allowsHitTesting(controlsVisible)
                .animation(.easeInOut(duration: 0.26), value: controlsVisible)

                Spacer()
            }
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
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.35)) {
                    isBooting = false
                }
            }
        }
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
    let onPointerInteraction: () -> Void
    let onRequestFullScreenChange: (Bool) -> Void
    let onProgressSignal: (Double, Double, Int?, Int?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onLoaded: onLoaded,
            onRequestFullScreenChange: onRequestFullScreenChange,
            onProgressSignal: onProgressSignal
        )
    }

    func makeNSView(context: Context) -> PointerObservingWebContainer {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        // Disable fragile HTML5 element fullscreen (which tears down when clicking Subtitle/CC popups)
        // and route fullscreen cleanly to Native macOS Window Full Screen instead!
        config.preferences.isElementFullscreenEnabled = false

        // 1. Native macOS Fullscreen Bridge (routes player's fullscreen icon to NSWindow.toggleFullScreen
        //    so Subtitle / CC / Audio / Quality menus NEVER exit fullscreen!)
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

        // 2. Main-frame-only passive progress listener at documentEnd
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

        // Keep native macOS Safari WebKit User-Agent for full desktop MSE/HLS compatibility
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
        context.coordinator.onRequestFullScreenChange = onRequestFullScreenChange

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
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: "watchlyProgress")
        container.webView.configuration.userContentController.removeScriptMessageHandler(forName: "watchlyFullscreen")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let onLoaded: () -> Void
        var onRequestFullScreenChange: (Bool) -> Void
        let onProgressSignal: (Double, Double, Int?, Int?) -> Void
        var lastRequestedURL: URL?
        var lastReloadNonce: Int = 0
        var lastFullScreenState: Bool = false

        private let allowedMainHosts = ["vidfast.vc", "vidfast.pro", "vidfast.in", "vidfast.to", "vidfast.net"]

        init(
            onLoaded: @escaping () -> Void,
            onRequestFullScreenChange: @escaping (Bool) -> Void,
            onProgressSignal: @escaping (Double, Double, Int?, Int?) -> Void
        ) {
            self.onLoaded = onLoaded
            self.onRequestFullScreenChange = onRequestFullScreenChange
            self.onProgressSignal = onProgressSignal
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let flag = lastFullScreenState ? "true" : "false"
            webView.evaluateJavaScript("window.__watchlySetNativeFS && window.__watchlySetNativeFS(\(flag));", completionHandler: nil)
            onLoaded()
        }

        // Block off-domain top-level ad redirects while allowing all video/subtitle subframes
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

        // Silently block ad popups (window.open / target="_blank") so clicking Subtitle NEVER steals focus or exits fullscreen
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            nil
        }

        // Native macOS file picker if the user chooses "Upload custom subtitle (.srt/.vtt)" inside the player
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
