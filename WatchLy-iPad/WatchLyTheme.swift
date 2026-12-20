import SwiftUI
import UIKit

// MARK: - WatchLy × Netflix Design Tokens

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

    /// Device idiom helper for adaptive iPhone vs iPad typography & spacing
    static var isPhone: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    static var editionLabel: String {
        isPhone ? "iPhone Edition" : "iPad Edition"
    }
}

// MARK: - Brand Lockup (Logo + WatchLy Wordmark)

struct WatchLyBrandLockup: View {
    var iconSize: CGFloat = 34
    var fontSize: CGFloat = 21
    var showWordmark: Bool = true
    var showGlow: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                if showGlow {
                    Circle()
                        .fill(WatchLyTheme.brandGradient)
                        .frame(width: iconSize * 1.15, height: iconSize * 1.15)
                        .blur(radius: 16)
                        .opacity(0.45)
                }
                Image("WatchLyLogo")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
                    .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.23, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: iconSize * 0.23, style: .continuous)
                            .stroke(.white.opacity(0.16), lineWidth: 0.8)
                    )
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
            }

            if showWordmark {
                HStack(spacing: 0) {
                    Text("Watch")
                        .font(.system(size: fontSize, weight: .bold, design: .default))
                        .foregroundStyle(.white)
                    Text("Ly")
                        .font(.system(size: fontSize, weight: .bold, design: .default))
                        .foregroundStyle(WatchLyTheme.brandGradient)
                }
                .tracking(-0.4)
                .shadow(color: .black.opacity(0.55), radius: 6, y: 2)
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
            // Crisp 8-direction outline stroke mimicking Netflix's hollow Top 10 typography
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
        .shadow(color: .black.opacity(0.7), radius: compact ? 6 : 10, x: 3, y: 3)
        .allowsHitTesting(false)
    }
}

// MARK: - Quality / Metadata Pill

struct QualityBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .overlay(
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .stroke(.white.opacity(0.36), lineWidth: 1)
            )
    }
}

// MARK: - Tactile Netflix Card Press Style

struct CinemaCardButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: configuration.isPressed)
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

// MARK: - Zero-Flicker Cached Image Loader (120Hz ProMotion Friendly)

final class WatchLyImageCache {
    static let shared = WatchLyImageCache()
    private let cache: NSCache<NSURL, UIImage> = {
        let c = NSCache<NSURL, UIImage>()
        c.countLimit = 280
        c.totalCostLimit = 140 * 1024 * 1024
        return c
    }()

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ image: UIImage, for url: URL) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        cache.setObject(image, forKey: url as NSURL, cost: cost)
    }
}

struct CachedImage<Placeholder: View>: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?
    @State private var loadedURL: URL?

    var body: some View {
        let cached = url.flatMap { WatchLyImageCache.shared.image(for: $0) }
        let displayImage = (loadedURL == url ? loadedImage : nil) ?? cached

        ZStack {
            if let uiImage = displayImage {
                Image(uiImage: uiImage)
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
                      let uiImage = UIImage(data: data) else { return }
                WatchLyImageCache.shared.store(uiImage, for: url)
                await MainActor.run {
                    withAnimation(.easeOut(duration: 0.22)) {
                        loadedImage = uiImage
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

// MARK: - Apple Liquid Glass Modifiers (iOS 26+ Native .glassEffect + Specular Fallback)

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
        if #available(iOS 26.0, *) {
            // Pure single-pass native Apple Liquid Glass — zero extra stroke/shadow overlays so ProMotion stays locked at 120fps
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
        if #available(iOS 26.0, *) {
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
