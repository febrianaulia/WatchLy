import AVFoundation
import SwiftUI
import AppKit
import CoreText

// MARK: - Design Tokens

enum WatchLyRadius {
    static let tag: CGFloat = 3
    static let control: CGFloat = 4
    static let chip: CGFloat = 6
    static let card: CGFloat = 8
    static let hero: CGFloat = 16
}

/// Gutters and card sizes shared by the nav, the hero, and every rail, so their left edges line up.
struct WatchLyGridMetrics: Equatable {
    let width: CGFloat

    var sidePadding: CGFloat { min(60, max(32, (width * 0.034).rounded())) }
    var gap: CGFloat { 8 }
    var contentWidth: CGFloat { max(0, width - sidePadding * 2) }

    var railColumns: Int {
        switch width {
        case ..<1100: return 4
        case ..<1400: return 5
        case ..<1900: return 6
        default: return 7
        }
    }

    var gridColumns: Int { max(3, railColumns - 1) }

    var cardWidth: CGFloat { columnWidth(columns: railColumns, gap: gap) }
    var cardHeight: CGFloat { cardWidth * 9 / 16 }
    var gridCardWidth: CGFloat { columnWidth(columns: gridColumns, gap: gap) }

    private func columnWidth(columns: Int, gap: CGFloat) -> CGFloat {
        ((contentWidth - gap * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum WatchLyTheme {
    static let canvas = Color(hex: 0x141414)
    static let titleBar = Color(hex: 0x28272A)
    static let surface = Color(hex: 0x181818)
    static let surfaceCard = Color(hex: 0x2F2F2F)
    static let surfaceElevated = Color(hex: 0x2A2A2A)
    static let surfaceSelected = Color(hex: 0x333333)
    static let secondaryAction = Color(hex: 0x4A4A4A)

    static let accent = Color(hex: 0xE50914)
    static let accentText = Color(hex: 0xFF6B6B)
    static let statusSuccess = Color(hex: 0x46D369)

    /// The screen color of the logo on dark surfaces, shared by the wordmark.
    static let brandCream = Color(hex: 0xF4EFE6)

    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0xD2D2D2)
    static let textMuted = Color(hex: 0xA3A3A3)

    static let borderInteractive = Color(hex: 0x808080)
    static let borderSubtle = Color(hex: 0x404040)
    static let focusRing = Color.white

    static let windowBackground = NSColor(srgbRed: 20 / 255, green: 20 / 255, blue: 20 / 255, alpha: 1)

    static let navHeight: CGFloat = 70
    static let editionLabel = "Mac Edition"
}

// MARK: - Dynamic Type Scaling Modifier

struct WatchLyScaledFontModifier: ViewModifier {
    @ScaledMetric private var scaledSize: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo textStyle: Font.TextStyle) {
        _scaledSize = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: scaledSize, weight: weight, design: design))
    }
}

extension View {
    func watchLyFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        relativeTo textStyle: Font.TextStyle = .body
    ) -> some View {
        modifier(WatchLyScaledFontModifier(size: size, weight: weight, design: design, relativeTo: textStyle))
    }
}

// MARK: - Brand Lockup

struct WatchLyBrandLockup: View {
    var iconSize: CGFloat = 32
    var fontSize: CGFloat = 18
    var showIcon: Bool = true
    var showWordmark: Bool = true

    @ScaledMetric private var scaledWordmarkSize: CGFloat

    init(
        iconSize: CGFloat = 32,
        fontSize: CGFloat = 18,
        showIcon: Bool = true,
        showWordmark: Bool = true
    ) {
        self.iconSize = iconSize
        self.fontSize = fontSize
        self.showIcon = showIcon
        self.showWordmark = showWordmark
        _scaledWordmarkSize = ScaledMetric(wrappedValue: fontSize, relativeTo: .headline)
    }

    var body: some View {
        HStack(spacing: showIcon && showWordmark ? max(8, iconSize * 0.30) : 0) {
            if showIcon && iconSize > 0 {
                Image("WatchLyLogo")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
                    .accessibilityHidden(true)
            }

            if showWordmark {
                wordmark
                    .foregroundStyle(WatchLyTheme.brandCream)
                    .background { wordmark.foregroundStyle(WatchLyTheme.accent).blur(radius: fontSize * 0.42) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("WatchLy")
    }

    private var wordmark: some View {
        // The drawing keeps equal room above and below its capitals, which fill 100 of its 144 units
        Image("WatchLyWordmark")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(height: min(scaledWordmarkSize, fontSize * 1.45) * 0.78 * 1.44)
    }
}

// MARK: - Opening

/// Plays once when the app starts: the logo draws itself, and its bookmark lands on the hit of the sound at 0.86 s.
struct WatchLyIntro: View {
    let onEnd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var sound: AVAudioPlayer?

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: reduceMotion)) { context in
                // With reduced motion the finished logo stands still
                frame(at: reduceMotion ? 1.5 : context.date.timeIntervalSince(start), size: geo.size)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onEnd)
        .accessibilityHidden(true)
        .task {
            if !reduceMotion { playSound() }
            start = Date()
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.9 : 2.16))
            guard !Task.isCancelled else { return }
            onEnd()
        }
        .onDisappear {
            sound?.stop()
            #if os(iOS)
            // The video player expects the session as the system sets it up
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            try? AVAudioSession.sharedInstance().setCategory(.soloAmbient)
            #endif
        }
    }

    private func playSound() {
        #if os(iOS)
        // Follows the silent switch and leaves music from other apps playing
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
        sound = NSDataAsset(name: "IntroSound").flatMap { try? AVAudioPlayer(data: $0.data) }
        sound?.play()
    }

    private func frame(at time: Double, size: CGSize) -> some View {
        func ramp(_ from: Double, _ to: Double) -> Double { min(1, max(0, (time - from) / (to - from))) }
        func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
        func easeInOut(_ x: Double) -> Double { x * x * (3 - 2 * x) }

        let isTall = size.height > size.width
        // The mark is 90 by 74 units
        let unit = size.width * (isTall ? 0.30 : 0.15) / 90
        let wordHeight = 46 * 1.44 * unit
        let wordWidth = wordHeight * 620 / 144
        let gap = 24 * unit

        let open = easeOut(ramp(0.10, 0.45))
        let rise = easeOut(ramp(0.42, 0.72))
        let settle = ramp(0.86, 1.2)
        let ribbon = 74 * (pow(ramp(0.68, 0.86), 2.2) + 0.13 * sin(settle * .pi * 2) * exp(-3.2 * settle))
        let nudge = 5 * sin(settle * .pi * 2.4) * exp(-4 * settle)
        let glow = time < 0.86 ? 0.9 * pow(ramp(0.72, 0.86), 2) : 0.28 + 0.62 * exp(-5 * (time - 0.86))
        let slide = easeInOut(ramp(0.96, 1.34))
        let scale = 1 - (isTall ? 0.38 : 0.14) * slide + 0.02 * ramp(1.34, 1.9)

        return ZStack {
            WatchLyTheme.canvas
            ZStack {
                Ellipse()
                    .fill(WatchLyTheme.accent.opacity(glow * 0.55))
                    .frame(width: 150 * unit, height: 84 * unit)
                    .blur(radius: 34 * unit)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 9 * unit * min(1, rise + 0.1), style: .continuous)
                        .fill(WatchLyTheme.brandCream)
                        .frame(width: 90 * unit * open, height: max(1.6, 56 * rise) * unit)
                        .position(x: 45 * unit, y: 28 * unit)
                    BookmarkShape()
                        .fill(WatchLyTheme.accent)
                        .frame(width: 24 * unit, height: max(0, ribbon) * unit)
                        .offset(x: 51 * unit)
                }
                .frame(width: 90 * unit, height: 74 * unit)
                .offset(y: nudge * unit)
                .overlay(alignment: .leading) {
                    let word = Image("WatchLyWordmark").resizable()
                    word
                        .foregroundStyle(WatchLyTheme.brandCream)
                        .background { word.foregroundStyle(WatchLyTheme.accent).blur(radius: 9 * unit) }
                        .frame(width: wordWidth, height: wordHeight)
                        .mask(alignment: .leading) {
                            Rectangle()
                                .frame(width: (wordWidth + 40 * unit) * easeInOut(ramp(1.02, 1.42)), height: wordHeight * 2)
                                .offset(x: -20 * unit)
                        }
                        .offset(x: 90 * unit + gap, y: -9 * unit)
                }
                .offset(x: -(wordWidth + gap) / 2 * slide)
                .scaleEffect(scale)
            }
            .opacity(1 - easeInOut(ramp(1.70, 1.90)))
        }
        .opacity(1 - easeInOut(ramp(1.84, 2.16)))
    }
}

// MARK: - Catalog Labels

/// Labels a card may carry, limited to facts TMDB reports for the loaded catalog.
struct WatchLyCatalogFlags: Equatable {
    var topTen: Set<String> = []
    var airingThisWeek: Set<String> = []

    // TMDB dates carry no time zone, so both parsing and display stay in GMT
    private static let premiereStyle: Date.FormatStyle = {
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        style.locale = Locale(identifier: "en_US")
        style.timeZone = .gmt
        return style
    }()

    func isTopTen(_ item: MediaItem) -> Bool {
        topTen.contains(item.key)
    }

    func ribbon(for item: MediaItem, now: Date = .now) -> String? {
        if let premiere = item.premiereDate {
            if premiere > now {
                return "Coming \(premiere.formatted(Self.premiereStyle))"
            }
            if now.timeIntervalSince(premiere) < 45 * 86_400 {
                return item.isTV ? "New Series" : "New Movie"
            }
        }
        return airingThisWeek.contains(item.key) ? "Airing This Week" : nil
    }
}

struct TopTenBadge: View {
    var scale: CGFloat = 1

    var body: some View {
        VStack(spacing: -1.5 * scale) {
            Text("TOP")
                .font(.system(size: 6.5 * scale, weight: .black))
            Text("10")
                .font(.system(size: 11 * scale, weight: .heavy))
        }
        .foregroundStyle(WatchLyTheme.textPrimary)
        .frame(width: 20 * scale, height: 24 * scale)
        .background(WatchLyTheme.accent, in: UnevenRoundedRectangle(bottomTrailingRadius: WatchLyRadius.control))
        .accessibilityHidden(true)
    }
}

struct CardRibbon: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(WatchLyTheme.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .frame(height: 19)
            .background(
                WatchLyTheme.accent,
                in: UnevenRoundedRectangle(topLeadingRadius: WatchLyRadius.tag, topTrailingRadius: WatchLyRadius.tag)
            )
            .accessibilityHidden(true)
    }
}

struct AgeRatingBox: View {
    let text: String

    var body: some View {
        Text(text)
            .watchLyFont(size: 12, weight: .regular, relativeTo: .caption)
            .foregroundStyle(WatchLyTheme.textSecondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .overlay(
                Rectangle().stroke(WatchLyTheme.borderInteractive, lineWidth: 1)
            )
            .accessibilityLabel("Rated \(text)")
    }
}

// MARK: - Top 10 Numeral

/// Digit outlines as a path, so the numeral strokes cleanly at any size. Anchored to the trailing edge.
struct RankNumeralShape: Shape {
    let rank: Int

    func path(in rect: CGRect) -> Path {
        let outline = Self.outline(for: rank)
        let bounds = outline.boundingRect
        guard bounds.width > 0, bounds.height > 0 else { return Path() }

        let scaleY = rect.height / bounds.height
        let scaleX = min(scaleY, rect.width / bounds.width)
        let transform = CGAffineTransform(translationX: rect.maxX - bounds.width * scaleX, y: rect.maxY)
            .scaledBy(x: scaleX, y: -scaleY)
            .translatedBy(x: -bounds.minX, y: -bounds.minY)
        return outline.applying(transform)
    }

    /// The width a numeral really takes inside `size`; a 1 is much narrower than its slot.
    static func drawnWidth(rank: Int, in size: CGSize) -> CGFloat {
        let bounds = outline(for: rank).boundingRect
        guard bounds.width > 0, bounds.height > 0 else { return size.width }
        return min(size.width, bounds.width * size.height / bounds.height)
    }

    private static func outline(for rank: Int) -> Path {
        let font = NSFont.systemFont(ofSize: 200, weight: .bold, width: rank > 9 ? .compressed : .standard)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(rank), attributes: [.font: font]))
        var path = Path()
        for case let run as CTRun in CTLineGetGlyphRuns(line) as NSArray {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for index in 0..<count {
                guard let glyph = CTFontCreatePathForGlyph(font, glyphs[index], nil) else { continue }
                path.addPath(
                    Path(glyph),
                    transform: CGAffineTransform(translationX: positions[index].x, y: positions[index].y)
                )
            }
        }
        // SF draws digits from overlapping contours, and a stroke would show every overlap
        return path.normalized(eoFill: false)
    }
}

struct RankNumeral: View {
    let rank: Int
    var isFilled = false

    var body: some View {
        ZStack {
            if isFilled {
                RankNumeralShape(rank: rank).fill(.black)
            }
            RankNumeralShape(rank: rank)
                .stroke(WatchLyTheme.borderInteractive, lineWidth: isFilled ? 3.5 : 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Smoke Backdrop

/// The navigation's background once a page scrolls: an even, darkened blur that thins out below the bar.
struct SmokeBackdrop: View {
    /// How far the smoke reaches below the bar it sits behind.
    static let drift: CGFloat = 34

    /// Where the fade starts, measured up from the bar's bottom edge so it stays clear of the labels.
    private static let lead: CGFloat = 12

    // Smoothstep, because a straight two-stop fade leaves a visible line where it begins and ends
    private static let fade = Gradient(stops: (0...10).map { step in
        let t = Double(step) / 10
        return .init(color: .black.opacity(1 - t * t * (3 - 2 * t)), location: t)
    })

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
            // Never under 66% black, so the labels stay readable over a light poster
            LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.66)], startPoint: .top, endPoint: .bottom)
        }
        .mask {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(gradient: Self.fade, startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.drift + Self.lead)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Menu Arrow

/// Drawn as a shape because an SF Symbol in a menu label becomes a second, unnamed VoiceOver button.
struct MenuArrow: Shape {
    static let size = CGSize(width: 9, height: 6)

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

// MARK: - Page Indicator

/// The dash row that shows a rail's page and the hero's slide.
struct PageDashes: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                Rectangle()
                    .fill(index == current ? WatchLyTheme.textPrimary : WatchLyTheme.borderInteractive)
                    .frame(width: 12, height: 2)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Controls

private struct InertKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True for a page behind an open window: disabled for focus, but not drawn as disabled.
    var watchLyIsInert: Bool {
        get { self[InertKey.self] }
        set { self[InertKey.self] = newValue }
    }
}

/// Shared press, hover, focus, and disabled treatment; the radius sets the shape of the focus ring.
struct WatchLyControlStyle: ButtonStyle {
    var cornerRadius: CGFloat = WatchLyRadius.control
    var hoverBrightness: Double = 0.10

    func makeBody(configuration: Configuration) -> some View {
        ControlBody(configuration: configuration, cornerRadius: cornerRadius, hoverBrightness: hoverBrightness)
    }

    private struct ControlBody: View {
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.watchLyIsInert) private var isInert
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var isHovered = false
        let configuration: Configuration
        let cornerRadius: CGFloat
        let hoverBrightness: Double

        private var opacity: Double {
            if !isEnabled && !isInert { return 0.5 }
            return configuration.isPressed ? 0.85 : 1
        }

        var body: some View {
            configuration.label
                .brightness(isHovered && isEnabled ? hoverBrightness : 0)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
                .opacity(opacity)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius + 2, style: .continuous)
                        .stroke(WatchLyTheme.focusRing, lineWidth: isFocused ? 2 : 0)
                        .padding(-3)
                )
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
                .onHover { isHovered = $0 }
                .watchLyPointerCursor(enabled: isEnabled)
        }
    }
}

/// White for the one action a screen leads with, grey for everything beside it.
struct WatchLyActionButton: View {
    let title: String
    var symbol: String? = nil
    var isPrimary = true
    var isBusy = false
    var fillsWidth = false
    var height: CGFloat = 36
    var cornerRadius: CGFloat = WatchLyRadius.control
    var fontSize: CGFloat = 14
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if isBusy {
                    ProgressView()
                        .controlSize(.small)
                        .environment(\.colorScheme, isPrimary ? .light : .dark)
                } else if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: fontSize, weight: .bold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .watchLyFont(size: fontSize, weight: .bold, relativeTo: .headline)
                    .fixedSize()
            }
            .foregroundStyle(isPrimary ? Color.black : WatchLyTheme.textPrimary)
            .padding(.horizontal, height * 0.52)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height)
            .background(
                isPrimary ? WatchLyTheme.textPrimary : WatchLyTheme.secondaryAction,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: cornerRadius, hoverBrightness: isPrimary ? -0.12 : 0.08))
    }
}

/// One option in a row of filters: solid white when selected, outlined otherwise.
struct WatchLyFilterCapsule: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(isSelected ? Color.black : WatchLyTheme.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(isSelected ? WatchLyTheme.textPrimary : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : WatchLyTheme.borderInteractive, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 17))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Round icon control on the preview card, the detail window, and More Like This.
struct WatchLyCircleButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 34
    var isPrimary = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: isPrimary ? .black : .semibold))
                .foregroundStyle(isPrimary ? Color.black : WatchLyTheme.textPrimary)
                .frame(width: size, height: size)
                .background(isPrimary ? WatchLyTheme.textPrimary : WatchLyTheme.surfaceElevated.opacity(0.75), in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(isHovered ? WatchLyTheme.textPrimary : WatchLyTheme.borderInteractive, lineWidth: 1.5)
                        .opacity(isPrimary ? 0 : 1)
                )
                .contentShape(Circle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: size / 2, hoverBrightness: isPrimary ? -0.12 : 0))
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
        .help(label)
    }
}

/// Thin watched-time line: red over a light track, always paired with a text value or label.
struct WatchedBar: View {
    let progress: Double
    var height: CGFloat = 3
    var track: Color = WatchLyTheme.textPrimary

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                track
                WatchLyTheme.accent
                    .frame(width: geo.size.width * CGFloat(min(1, max(0.03, progress))))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

private struct WatchLyPointerCursorModifier: ViewModifier {
    var enabled: Bool = true
    @State private var isHovered = false

    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.pointerStyle(enabled ? .link : nil)
        } else {
            content
                .onHover { hovering in
                    guard hovering != isHovered, enabled || isHovered else { return }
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
}

extension View {
    func watchLyPointerCursor(enabled: Bool = true) -> some View {
        modifier(WatchLyPointerCursorModifier(enabled: enabled))
    }
}

// MARK: - Window Chrome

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
    }

    private func configure(window: NSWindow, coordinator: Coordinator) {
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = WatchLyTheme.windowBackground
        window.collectionBehavior.insert(.fullScreenPrimary)
        coordinator.attach(to: window)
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
            onFullScreenChanged(window.styleMask.contains(.fullScreen))

            let changes: [(Notification.Name, Bool)] = [
                (NSWindow.willEnterFullScreenNotification, true),
                (NSWindow.willExitFullScreenNotification, false)
            ]
            observers = changes.map { name, isFullScreen in
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    self?.onFullScreenChanged(isFullScreen)
                }
            }
        }

        private func detach() {
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers.removeAll()
        }

        deinit {
            detach()
        }
    }
}

// MARK: - Loading Placeholder

struct ShimmerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1.0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WatchLyTheme.surfaceElevated
                if !reduceMotion {
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.06), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.65)
                    .offset(x: phase * geo.size.width * 1.4)
                }
            }
            .clipped()
            .onAppear {
                guard !reduceMotion else { return }
                phase = -1.0
                withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                    phase = 1.2
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Cached Image Loader

final class WatchLyImageCache {
    static let shared = WatchLyImageCache()
    private let cache: NSCache<NSURL, NSImage> = {
        let c = NSCache<NSURL, NSImage>()
        c.countLimit = 320
        c.totalCostLimit = 180 * 1024 * 1024
        return c
    }()
    private let tintLock = NSLock()
    private var tintCache: [URL: Color] = [:]

    func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ image: NSImage, for url: URL) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: url as NSURL, cost: max(1, cost))
    }

    func clear() {
        cache.removeAllObjects()
        tintLock.withLock { tintCache.removeAll() }
    }

    func cachedTint(for url: URL) -> Color? {
        tintLock.withLock { tintCache[url] }
    }

    private func storeTint(_ color: Color, for url: URL) {
        tintLock.withLock { tintCache[url] = color }
    }

    func preloadImage(for url: URL) async {
        if image(for: url) != nil { return }
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let nsImage = NSImage(data: data) else { return }
        store(nsImage, for: url)
    }

    func ambientTint(for url: URL) async -> Color? {
        if let existing = cachedTint(for: url) {
            return existing
        }
        await preloadImage(for: url)
        guard let cgImage = image(for: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let extracted = await Task.detached(priority: .utility) {
            Self.extractAmbientTint(from: cgImage)
        }.value
        guard let extracted else { return nil }
        storeTint(extracted, for: url)
        return extracted
    }

    private nonisolated static func extractAmbientTint(from cgImage: CGImage) -> Color? {
        let side = 8
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(
            data: &pixels,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.interpolationQuality = .low
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        var weightedR = 0.0
        var weightedG = 0.0
        var weightedB = 0.0
        var totalWeight = 0.0

        for idx in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[idx]) / 255.0
            let g = Double(pixels[idx + 1]) / 255.0
            let b = Double(pixels[idx + 2]) / 255.0
            let maxC = max(r, max(g, b))
            let minC = min(r, min(g, b))
            let sat = maxC > 0 ? (maxC - minC) / maxC : 0
            // Favor mid-tone chromatic pixels over pure black letterboxing or blown highlights
            let weight = 0.25 + (sat * 1.4) * (1.0 - abs(maxC - 0.55))
            weightedR += r * weight
            weightedG += g * weight
            weightedB += b * weight
            totalWeight += weight
        }

        guard totalWeight > 0 else { return nil }
        let average = NSColor(
            srgbRed: weightedR / totalWeight,
            green: weightedG / totalWeight,
            blue: weightedB / totalWeight,
            alpha: 1
        )
        // Fixed brightness keeps white nav and heading text above 10:1 on any artwork
        return Color(
            hue: Double(average.hueComponent),
            saturation: Double(min(average.saturationComponent, 0.36)),
            brightness: 0.25
        )
    }
}

struct WatchLyTitleLogo<Fallback: View>: View {
    let logoURL: URL?
    let title: String
    let maxWidth: CGFloat
    let maxHeight: CGFloat
    var alignment: Alignment = .leading
    @ViewBuilder let fallback: () -> Fallback

    var body: some View {
        Group {
            if let logoURL {
                CachedImage(
                    url: logoURL,
                    contentMode: .fit,
                    placeholder: { fallback() },
                    failure: { fallback() }
                )
                .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: alignment)
                .shadow(color: .black.opacity(0.55), radius: 8, y: 1)
            } else {
                fallback()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
    }
}

struct CachedImage<Placeholder: View, Failure: View>: View {
    private enum LoadState {
        case loading
        case loaded(NSImage, URL)
        case failed
    }

    let url: URL?
    var contentMode: ContentMode = .fill
    @ViewBuilder let placeholder: () -> Placeholder
    @ViewBuilder let failure: () -> Failure

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var state: LoadState = .loading

    init(
        url: URL?,
        contentMode: ContentMode = .fill,
        @ViewBuilder placeholder: @escaping () -> Placeholder,
        @ViewBuilder failure: @escaping () -> Failure
    ) {
        self.url = url
        self.contentMode = contentMode
        self.placeholder = placeholder
        self.failure = failure
    }

    var body: some View {
        let cached = url.flatMap { WatchLyImageCache.shared.image(for: $0) }

        ZStack {
            if let nsImage = cached {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                switch state {
                case .loaded(let nsImage, let loadedURL) where loadedURL == url:
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .transition(reduceMotion ? .identity : .opacity.animation(.easeOut(duration: 0.2)))
                case .failed:
                    failure()
                default:
                    if url == nil {
                        failure()
                    } else {
                        // Leaves at once, so a text placeholder never overlaps the title in the artwork
                        placeholder().transition(.identity)
                    }
                }
            }
        }
        .task(id: url) {
            guard let url else {
                state = .failed
                return
            }
            if let existing = WatchLyImageCache.shared.image(for: url) {
                state = .loaded(existing, url)
                return
            }
            state = .loading
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled else { return }
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      let nsImage = NSImage(data: data) else {
                    await MainActor.run { state = .failed }
                    return
                }
                WatchLyImageCache.shared.store(nsImage, for: url)
                await MainActor.run {
                    if reduceMotion {
                        state = .loaded(nsImage, url)
                    } else {
                        withAnimation(.easeOut(duration: 0.2)) {
                            state = .loaded(nsImage, url)
                        }
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    state = .failed
                }
            }
        }
    }
}

// MARK: - Scroll Offset Preference Key

struct ScrollOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
