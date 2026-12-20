import SwiftUI
import AppKit

// MARK: - WatchLy × Netflix Design Tokens (macOS Native)

enum WatchLyTheme {
    /// Deep OLED-friendly Netflix cinema canvas
    static let canvas = Color(red: 0.043, green: 0.043, blue: 0.055) // #0B0B0E
    /// Elevated sheet & card container surface
    static let surface = Color(red: 0.086, green: 0.086, blue: 0.102) // #16161A
    /// Higher elevation chips, buttons, modals
    static let surfaceElevated = Color(red: 0.135, green: 0.137, blue: 0.165) // #22232A
    /// Subtle hairline border
    static let border = Color.white.opacity(0.11)
    /// Iconic Netflix crimson accent
    static let netflixRed = Color(red: 0.898, green: 0.035, blue: 0.078) // #E50914
    /// Netflix match-score green
    static let matchGreen = Color(red: 0.275, green: 0.827, blue: 0.412) // #46D369
    /// Classic cinema 4K Ultra HD gold-yellow accent
    static let gold4K = Color(red: 1.0, green: 0.80, blue: 0.20) // #FFCC33
    /// WatchLy logo iridescent gradient (cyan-violet → magenta → warm coral-gold)
    static let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.36, green: 0.72, blue: 1.0),
            Color(red: 0.76, green: 0.32, blue: 0.96),
            Color(red: 1.0, green: 0.48, blue: 0.34)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    /// Text hierarchy
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.72)
    static let textMuted = Color.white.opacity(0.46)

    static let isPhone = false
    static let editionLabel = "Mac Edition"
}

// MARK: - Brand Lockup (Logo + Snow-Sparkle Aura + Shimmering WatchLy Wordmark)

struct WatchLyBrandLockup: View {
    var iconSize: CGFloat = 34
    var fontSize: CGFloat = 21
    var showIcon: Bool = true
    var showWordmark: Bool = true
    var showGlow: Bool = false
    var showSnowSparkles: Bool = true
    var showTextShimmer: Bool = true

    @State private var shimmerPhase: CGFloat = -1.2

    var body: some View {
        HStack(spacing: showIcon && showWordmark ? max(10, iconSize * 0.34) : 0) {
            if showIcon && iconSize > 0 {
                ZStack {
                    if showGlow || showSnowSparkles {
                        Circle()
                            .fill(WatchLyTheme.brandGradient)
                            .frame(width: iconSize * 1.25, height: iconSize * 1.25)
                            .blur(radius: showGlow ? 18 : 11)
                            .opacity(showGlow ? 0.48 : 0.32)
                    }

                    Image("WatchLyLogo")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: iconSize, height: iconSize)
                        .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.23, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: iconSize * 0.23, style: .continuous)
                                .stroke(
                                    LinearGradient(
                                        colors: [.white.opacity(0.32), .white.opacity(0.10)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.9
                                )
                        )
                        .shadow(color: .black.opacity(0.50), radius: 6, y: 3)

                    if showSnowSparkles {
                        WatchLyLogoSnowSparkles(iconSize: iconSize)
                            .frame(width: iconSize * 1.72, height: iconSize * 1.62)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: iconSize, height: iconSize)
            }

            if showWordmark {
                shimmeringWordmark
            }
        }
    }

    private var baseWordmark: some View {
        Text("WATCHLY")
            .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            .tracking(fontSize * 0.14)
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        Color(red: 0.45, green: 0.80, blue: 1.0),
                        Color(red: 0.78, green: 0.44, blue: 0.98),
                        Color(red: 1.0, green: 0.48, blue: 0.56),
                        Color(red: 1.0, green: 0.68, blue: 0.40)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
    }

    @ViewBuilder
    private var shimmeringWordmark: some View {
        if showTextShimmer {
            baseWordmark
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .white.opacity(0.25), location: 0.36),
                                .init(color: .white.opacity(0.95), location: 0.50),
                                .init(color: .white.opacity(0.25), location: 0.64),
                                .init(color: .clear, location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: geo.size.width * 0.42)
                        .offset(x: shimmerPhase * geo.size.width)
                    }
                    .mask(baseWordmark)
                    .allowsHitTesting(false)
                }
                .shadow(color: Color(red: 0.76, green: 0.36, blue: 0.96).opacity(0.32), radius: 8, y: 1)
                .shadow(color: .black.opacity(0.55), radius: 5, y: 2)
                .onAppear {
                    shimmerPhase = -0.65
                    withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: false).delay(0.4)) {
                        shimmerPhase = 1.45
                    }
                }
        } else {
            baseWordmark
                .shadow(color: .black.opacity(0.55), radius: 6, y: 2)
        }
    }
}

/// Lightweight GPU-drawn floating snow dust & starlight sparkles orbiting the WatchLy icon (Lumora-inspired)
private struct WatchLyLogoSnowSparkles: View {
    let iconSize: CGFloat

    private struct Particle {
        let baseX: Double   // normalized -0.5 ... 0.5
        let baseY: Double   // normalized -0.5 ... 0.5
        let size: Double    // scale multiplier
        let speed: Double
        let phase: Double
        let kind: Int       // 0 = soft snow dot, 1 = diamond flake, 2 = 4-point star sparkle
    }

    private let particles: [Particle] = [
        Particle(baseX: -0.34, baseY: -0.36, size: 1.00, speed: 0.85, phase: 0.0, kind: 1),
        Particle(baseX: -0.22, baseY: -0.40, size: 0.68, speed: 1.15, phase: 1.4, kind: 0),
        Particle(baseX:  0.26, baseY: -0.24, size: 1.25, speed: 0.75, phase: 2.1, kind: 2),
        Particle(baseX:  0.34, baseY: -0.14, size: 0.72, speed: 1.05, phase: 3.3, kind: 0),
        Particle(baseX:  0.22, baseY:  0.28, size: 0.95, speed: 0.90, phase: 0.9, kind: 0),
        Particle(baseX:  0.38, baseY:  0.32, size: 0.88, speed: 0.70, phase: 4.2, kind: 1),
        Particle(baseX: -0.18, baseY:  0.40, size: 0.92, speed: 0.80, phase: 2.7, kind: 1),
        Particle(baseX:  0.08, baseY: -0.34, size: 0.78, speed: 1.20, phase: 5.0, kind: 2),
        Particle(baseX: -0.38, baseY:  0.14, size: 0.65, speed: 0.95, phase: 1.9, kind: 0)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let w = size.width
                let h = size.height
                let unit = max(2.2, iconSize * 0.085)

                for p in particles {
                    let driftX = sin(t * p.speed + p.phase) * (w * 0.045)
                    let driftY = cos(t * p.speed * 0.85 + p.phase) * (h * 0.055)
                    let x = w * (0.5 + p.baseX) + driftX
                    let y = h * (0.5 + p.baseY) + driftY
                    let twinkle = 0.42 + 0.58 * (0.5 + 0.5 * sin(t * (p.speed * 2.1) + p.phase * 1.7))
                    let r = unit * p.size * (0.85 + 0.25 * twinkle)

                    switch p.kind {
                    case 0:
                        // Soft glowing snow dot
                        let rect = CGRect(x: x - r * 0.55, y: y - r * 0.55, width: r * 1.1, height: r * 1.1)
                        ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(twinkle * 0.92)))

                    case 1:
                        // Crisp snow crystal diamond
                        var path = Path()
                        path.move(to: CGPoint(x: x, y: y - r * 0.85))
                        path.addLine(to: CGPoint(x: x + r * 0.75, y: y))
                        path.addLine(to: CGPoint(x: x, y: y + r * 0.85))
                        path.addLine(to: CGPoint(x: x - r * 0.75, y: y))
                        path.closeSubpath()
                        ctx.fill(path, with: .color(.white.opacity(twinkle * 0.95)))

                    default:
                        // 4-point luminous star sparkle
                        let outer = r * 1.35
                        let inner = r * 0.30
                        var star = Path()
                        star.move(to: CGPoint(x: x, y: y - outer))
                        star.addLine(to: CGPoint(x: x + inner, y: y - inner))
                        star.addLine(to: CGPoint(x: x + outer, y: y))
                        star.addLine(to: CGPoint(x: x + inner, y: y + inner))
                        star.addLine(to: CGPoint(x: x, y: y + outer))
                        star.addLine(to: CGPoint(x: x - inner, y: y + inner))
                        star.addLine(to: CGPoint(x: x - outer, y: y))
                        star.addLine(to: CGPoint(x: x - inner, y: y - inner))
                        star.closeSubpath()
                        ctx.fill(star, with: .color(.white.opacity(twinkle)))
                    }
                }
            }
        }
    }
}

/// Compact mini badge matching Netflix's "N SERIES" / "N FILM" treatment
struct WatchLyOriginalTag: View {
    let label: String

    var body: some View {
        HStack(spacing: 7) {
            Image("WatchLyLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text(label)
                .font(.system(size: 11, weight: .heavy))
                .tracking(3.2)
                .foregroundStyle(.white.opacity(0.88))
        }
    }
}

// MARK: - Iconic Netflix Top 10 Red Box Badge

struct NetflixTop10Badge: View {
    var compact: Bool = false

    var body: some View {
        VStack(spacing: -2) {
            Text("TOP")
                .font(.system(size: compact ? 7 : 8.5, weight: .black))
                .tracking(0.5)
            Text("10")
                .font(.system(size: compact ? 11 : 13.5, weight: .heavy, design: .default))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, compact ? 5 : 6.5)
        .padding(.vertical, compact ? 3 : 4)
        .background(WatchLyTheme.netflixRed, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

// MARK: - Iconic Giant Outlined Top 10 Ranking Number

struct NetflixRankNumber: View {
    let rank: Int
    var compact: Bool = false

    private var rankText: String { String(rank) }

    private var fontSize: CGFloat {
        if compact {
            return rank == 10 ? 96 : 114
        }
        return rank == 10 ? 132 : 158
    }

    private var trackingAmount: CGFloat {
        if compact {
            return rank == 10 ? -9 : -3
        }
        return rank == 10 ? -13 : -4
    }

    private var strokeWidth: CGFloat {
        compact ? 1.8 : 2.4
    }

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { idx in
                let angle = Double(idx) * (.pi / 4.0)
                let dx = CGFloat(cos(angle)) * strokeWidth
                let dy = CGFloat(sin(angle)) * strokeWidth
                Text(rankText)
                    .font(.system(size: fontSize, weight: .heavy, design: .default))
                    .tracking(trackingAmount)
                    .foregroundStyle(Color(white: 0.56))
                    .offset(x: dx, y: dy)
            }
            Text(rankText)
                .font(.system(size: fontSize, weight: .heavy, design: .default))
                .tracking(trackingAmount)
                .foregroundStyle(WatchLyTheme.canvas)
        }
        .fixedSize()
        .shadow(color: .black.opacity(0.7), radius: compact ? 6 : 10, x: 3, y: 3)
        .allowsHitTesting(false)
    }
}

// MARK: - Quality / Metadata Pill

struct QualityBadge: View {
    let text: String

    private var is4K: Bool { text.uppercased().contains("4K") }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: is4K ? .heavy : .bold))
            .tracking(is4K ? 0.5 : 0)
            .foregroundStyle(is4K ? WatchLyTheme.gold4K : .white.opacity(0.85))
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2.5)
            .background(
                (is4K ? Color.black.opacity(0.45) : Color.clear),
                in: RoundedRectangle(cornerRadius: 4, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(is4K ? WatchLyTheme.gold4K.opacity(0.55) : .white.opacity(0.36), lineWidth: 1)
            )
    }
}

// MARK: - Tactile Netflix Card Press Style & Native macOS Pointer Hover Lift

struct CinemaCardButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.80), value: configuration.isPressed)
    }
}

private struct WatchLyHoverLiftModifier: ViewModifier {
    var scale: CGFloat = 1.032
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovered ? scale : 1.0)
            .brightness(isHovered ? 0.04 : 0.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if isHovered {
                    isHovered = false
                    NSCursor.pop()
                }
            }
    }
}

extension View {
    func watchLyHoverLift(scale: CGFloat = 1.032) -> some View {
        modifier(WatchLyHoverLiftModifier(scale: scale))
    }
}

// MARK: - Native macOS Window Chrome Configurator & Titlebar Drag Region

struct WatchLyMacWindowConfigurator: NSViewRepresentable {
    let onFullScreenChanged: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFullScreenChanged: onFullScreenChanged)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            configure(window: window, coordinator: context.coordinator)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onFullScreenChanged = onFullScreenChanged
        DispatchQueue.main.async {
            guard let window = nsView.window else { return }
            configure(window: window, coordinator: context.coordinator)
        }
    }

    private func configure(window: NSWindow, coordinator: Coordinator) {
        window.appearance = NSAppearance(named: .darkAqua)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        window.backgroundColor = NSColor(red: 0.043, green: 0.043, blue: 0.055, alpha: 1.0)
        window.isOpaque = true
        window.isMovableByWindowBackground = false
        window.collectionBehavior.insert(.fullScreenPrimary)

        let isFullScreen = window.styleMask.contains(.fullScreen)
        if isFullScreen {
            if window.toolbar != nil {
                window.toolbar?.isVisible = false
                window.toolbar = nil
            }
        } else if window.toolbar == nil {
            Self.attachUnifiedToolbar(to: window)
        }

        coordinator.attach(to: window)
    }

    static func attachUnifiedToolbar(to window: NSWindow) {
        guard !window.styleMask.contains(.fullScreen), window.toolbar == nil else { return }
        window.backgroundColor = NSColor(red: 0.043, green: 0.043, blue: 0.055, alpha: 1.0)
        window.titlebarSeparatorStyle = .none
        let toolbar = NSToolbar(identifier: "WatchLyUnifiedTitlebar")
        toolbar.showsBaselineSeparator = false
        window.toolbar = toolbar
        window.toolbarStyle = .unified
    }

    static func detachToolbar(from window: NSWindow) {
        window.titlebarSeparatorStyle = .none
        window.toolbar?.isVisible = false
        window.toolbar = nil
        window.backgroundColor = .black
    }

    final class Coordinator {
        var onFullScreenChanged: (Bool) -> Void
        private weak var observedWindow: NSWindow?
        private var observers: [NSObjectProtocol] = []

        init(onFullScreenChanged: @escaping (Bool) -> Void) {
            self.onFullScreenChanged = onFullScreenChanged
        }

        func attach(to window: NSWindow) {
            guard observedWindow !== window else { return }
            detach()
            observedWindow = window

            let initial = window.styleMask.contains(.fullScreen)
            DispatchQueue.main.async {
                self.onFullScreenChanged(initial)
            }

            let nc = NotificationCenter.default
            observers.append(
                nc.addObserver(forName: NSWindow.willEnterFullScreenNotification, object: window, queue: .main) { [weak self, weak window] _ in
                    if let window {
                        WatchLyMacWindowConfigurator.detachToolbar(from: window)
                    }
                    self?.onFullScreenChanged(true)
                }
            )
            observers.append(
                nc.addObserver(forName: NSWindow.didEnterFullScreenNotification, object: window, queue: .main) { [weak self, weak window] _ in
                    if let window {
                        WatchLyMacWindowConfigurator.detachToolbar(from: window)
                    }
                    self?.onFullScreenChanged(true)
                }
            )
            observers.append(
                nc.addObserver(forName: NSWindow.willExitFullScreenNotification, object: window, queue: .main) { [weak self] _ in
                    self?.onFullScreenChanged(false)
                }
            )
            observers.append(
                nc.addObserver(forName: NSWindow.didExitFullScreenNotification, object: window, queue: .main) { [weak self, weak window] _ in
                    if let window {
                        WatchLyMacWindowConfigurator.attachUnifiedToolbar(to: window)
                    }
                    self?.onFullScreenChanged(false)
                }
            )
        }

        private func detach() {
            let nc = NotificationCenter.default
            observers.forEach { nc.removeObserver($0) }
            observers.removeAll()
        }

        deinit {
            detach()
        }
    }
}

/// Invisible drag surface placed behind empty areas of WatchLy's floating top header so users can drag the macOS window naturally
struct WatchLyWindowDragSurface: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        DraggableTitlebarView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DraggableTitlebarView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.performZoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}

// MARK: - Shimmer Skeleton Placeholder

struct ShimmerView: View {
    @State private var phase: CGFloat = -1.0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WatchLyTheme.surface
                LinearGradient(
                    colors: [.clear, .white.opacity(0.065), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: geo.size.width * 0.65)
                .offset(x: phase * geo.size.width * 1.4)
            }
            .clipped()
            .onAppear {
                withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                    phase = 1.2
                }
            }
        }
    }
}

// MARK: - Zero-Flicker Cached Image Loader (AppKit NSImage + 120Hz ProMotion Friendly)

final class WatchLyImageCache {
    static let shared = WatchLyImageCache()
    private let cache: NSCache<NSURL, NSImage> = {
        let c = NSCache<NSURL, NSImage>()
        c.countLimit = 320
        c.totalCostLimit = 180 * 1024 * 1024
        return c
    }()

    func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ image: NSImage, for url: URL) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: url as NSURL, cost: max(1, cost))
    }
}

struct CachedImage<Placeholder: View>: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: NSImage?
    @State private var loadedURL: URL?

    var body: some View {
        let cached = url.flatMap { WatchLyImageCache.shared.image(for: $0) }
        let displayImage = (loadedURL == url ? loadedImage : nil) ?? cached

        ZStack {
            if let nsImage = displayImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity.animation(.easeOut(duration: 0.22)))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                loadedImage = nil
                loadedURL = nil
                return
            }
            if let existing = WatchLyImageCache.shared.image(for: url) {
                loadedImage = existing
                loadedURL = url
                return
            }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled,
                      let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      let nsImage = NSImage(data: data) else { return }
                WatchLyImageCache.shared.store(nsImage, for: url)
                await MainActor.run {
                    withAnimation(.easeOut(duration: 0.22)) {
                        loadedImage = nsImage
                        loadedURL = url
                    }
                }
            } catch {
                // Keep placeholder silently on cancellation or offline failure
            }
        }
    }
}

// MARK: - Scroll Offset Preference Key for Transparent-to-Glass Floating Header

struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - Apple Liquid Glass Modifiers (macOS 26+ Native .glassEffect + Specular Fallback)

enum WatchLyGlassStyle {
    case dockClear
    case controlClear
    case frostedRegular
}

struct WatchLyLiquidGlassModifier<S: Shape>: ViewModifier {
    let style: WatchLyGlassStyle
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            switch style {
            case .dockClear:
                content
                    .glassEffect(interactive ? .clear.interactive() : .clear, in: shape)
            case .controlClear:
                content
                    .glassEffect(interactive ? .clear.interactive() : .clear, in: shape)
            case .frostedRegular:
                content
                    .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
            }
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape
                        .stroke(
                            LinearGradient(
                                colors: [.white.opacity(0.36), .white.opacity(0.08), .white.opacity(0.18)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                        .allowsHitTesting(false)
                )
        }
    }
}

struct WatchLyGlassGroup<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    func watchLyLiquidGlass<S: Shape>(
        _ style: WatchLyGlassStyle = .controlClear,
        in shape: S,
        interactive: Bool = true
    ) -> some View {
        modifier(WatchLyLiquidGlassModifier(style: style, shape: shape, interactive: interactive))
    }
}
