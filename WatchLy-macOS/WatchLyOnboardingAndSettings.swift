import SwiftUI

// MARK: - Branded WatchLy First-Launch Onboarding (macOS Native)

struct WatchLyOnboardingView: View {
    @ObservedObject var tmdb: TMDBService
    let onConnected: () -> Void

    @State private var tokenDraft = ""
    @State private var validating = false
    @State private var errorMessage: String?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WatchLyTheme.canvas.ignoresSafeArea()

                // Ambient Cinema Glow constrained strictly inside viewport
                ZStack {
                    Circle()
                        .fill(Color(red: 0.56, green: 0.22, blue: 0.90).opacity(0.22))
                        .frame(width: 520, height: 520)
                        .blur(radius: 130)
                        .offset(x: -geo.size.width * 0.26, y: -geo.size.height * 0.24)

                    Circle()
                        .fill(WatchLyTheme.netflixRed.opacity(0.18))
                        .frame(width: 480, height: 480)
                        .blur(radius: 130)
                        .offset(x: geo.size.width * 0.26, y: geo.size.height * 0.26)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                .allowsHitTesting(false)
                .ignoresSafeArea()

                // Invisible top window drag area
                VStack {
                    WatchLyWindowDragSurface()
                        .frame(height: 52)
                    Spacer()
                }
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 34) {
                        Spacer(minLength: max(36, geo.size.height * 0.10))

                        // WatchLy Hero Logo + Tagline
                        VStack(spacing: 18) {
                            WatchLyBrandLockup(iconSize: 84, fontSize: 42, showWordmark: true, showGlow: true)

                            Text("Unlimited cinema, crafted for Mac.")
                                .font(.system(size: min(geo.size.width * 0.036, 36), weight: .bold, design: .default))
                                .tracking(-0.7)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.white)

                            Text("Connect your free TMDB Read Access Token to unlock trending movies, series, Indonesian cinema, episodes, and instant streaming.")
                                .font(.system(size: 15.5))
                                .foregroundStyle(WatchLyTheme.textSecondary)
                                .multilineTextAlignment(.center)
                                .lineSpacing(5)
                                .frame(maxWidth: 560)
                        }

                        // Frosted Netflix-Style Auth Card
                        VStack(alignment: .leading, spacing: 18) {
                            Text("TMDB API READ ACCESS TOKEN")
                                .font(.system(size: 11.5, weight: .heavy))
                                .tracking(1.6)
                                .foregroundStyle(.white.opacity(0.66))

                            SecureField("Paste your TMDB Read Access Token (v4)", text: $tokenDraft)
                                .textFieldStyle(.plain)
                                .autocorrectionDisabled()
                                .font(.system(size: 15))
                                .foregroundStyle(.white)
                                .padding(16)
                                .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(.white.opacity(0.14), lineWidth: 1)
                                )
                                .onSubmit {
                                    if !tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !validating {
                                        Task { await connect() }
                                    }
                                }

                            if let errorMessage {
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(WatchLyTheme.netflixRed)
                                    Text(errorMessage)
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundStyle(WatchLyTheme.netflixRed)
                                }
                            }

                            Button {
                                Task { await connect() }
                            } label: {
                                HStack(spacing: 10) {
                                    if validating {
                                        ProgressView().tint(.white).controlSize(.small)
                                    }
                                    Text(validating ? "Connecting to TMDB..." : "Start Watching on WatchLy")
                                        .font(.system(size: 16, weight: .bold))
                                    if !validating {
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: 14.5, weight: .bold))
                                    }
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(WatchLyTheme.netflixRed, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .opacity(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
                            }
                            .buttonStyle(CinemaCardButtonStyle())
                            .watchLyHoverLift(scale: 1.015)
                            .disabled(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || validating)

                            HStack {
                                Link(destination: URL(string: "https://www.themoviedb.org/settings/api")!) {
                                    HStack(spacing: 6) {
                                        Text("Get free TMDB token")
                                        Image(systemName: "arrow.up.right")
                                            .font(.system(size: 11, weight: .bold))
                                    }
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.84))
                                }
                                Spacer()
                                Text("Stored securely on this Mac")
                                    .font(.system(size: 12))
                                    .foregroundStyle(WatchLyTheme.textMuted)
                            }
                            .padding(.top, 2)
                        }
                        .padding(28)
                        .frame(maxWidth: 560)
                        .background(WatchLyTheme.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(.white.opacity(0.12), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.55), radius: 30, y: 12)

                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 36)
                    .frame(width: geo.size.width)
                    .frame(minHeight: geo.size.height)
                }
            }
        }
    }

    private func connect() async {
        let clean = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        validating = true
        errorMessage = nil
        defer { validating = false }
        do {
            try await tmdb.validateToken(clean)
            tmdb.token = clean
            onConnected()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - WatchLy Settings Modal (macOS Native Sheet)

struct WatchLySettingsView: View {
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    let onTokenUpdated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var tokenDraft = ""
    @State private var saving = false
    @State private var statusMessage: String?
    @State private var statusIsError = false

    private let shortcuts: [(key: String, label: String)] = [
        ("⌘F", "Search catalog"),
        ("⌘1 – ⌘4", "Switch Home, Series, Movies, My List"),
        ("⌘R", "Refresh catalog"),
        ("⌘,", "Open Settings"),
        ("Esc", "Close Search, Detail, or Video Player")
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Native macOS Modal Header
            HStack {
                Text("Settings")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 32)
                    .background(WatchLyTheme.surfaceElevated, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.16), lineWidth: 1))
                    .buttonStyle(CinemaCardButtonStyle())
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(WatchLyTheme.surface.opacity(0.95))

            Divider().overlay(.white.opacity(0.08))

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    // Brand Header Card
                    HStack(spacing: 14) {
                        WatchLyBrandLockup(
                            iconSize: 52,
                            fontSize: 25,
                            showWordmark: true,
                            showGlow: true
                        )
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(WatchLyTheme.editionLabel)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(.white.opacity(0.90))
                            Text("v1.00")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(WatchLyTheme.textMuted)
                            Text("© 2026 Febrian Aulia")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.55))
                                .padding(.top, 2)
                        }
                    }
                    .padding(20)
                    .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(WatchLyTheme.border, lineWidth: 1)
                    )

                    // TMDB API Section
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("TMDB API Read Access Token")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            Spacer()
                            if !tmdb.token.isEmpty {
                                Label("Connected", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(WatchLyTheme.matchGreen)
                            }
                        }

                        SecureField("Paste TMDB Read Access Token", text: $tokenDraft)
                            .textFieldStyle(.plain)
                            .autocorrectionDisabled()
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                            .padding(13)
                            .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(.white.opacity(0.12), lineWidth: 1)
                            )

                        if let statusMessage {
                            Text(statusMessage)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(statusIsError ? WatchLyTheme.netflixRed : WatchLyTheme.matchGreen)
                        }

                        HStack(spacing: 12) {
                            Button {
                                Task { await verifyAndSave() }
                            } label: {
                                HStack(spacing: 8) {
                                    if saving { ProgressView().tint(.white).controlSize(.small) }
                                    Text(saving ? "Verifying..." : "Save & Connect")
                                        .font(.system(size: 14, weight: .bold))
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .frame(height: 40)
                                .background(WatchLyTheme.netflixRed, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                            .buttonStyle(CinemaCardButtonStyle())
                            .disabled(saving || tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            Spacer()

                            Link("Get Token ↗", destination: URL(string: "https://www.themoviedb.org/settings/api")!)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.78))
                        }
                    }
                    .padding(20)
                    .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(WatchLyTheme.border, lineWidth: 1)
                    )

                    // Library & History Management
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Library & Playback")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)

                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Continue Watching")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("\(store.continueWatching.count) titles in history")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(WatchLyTheme.textMuted)
                            }
                            Spacer()
                            Button("Clear") {
                                withAnimation { store.clearContinueWatching() }
                            }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(WatchLyTheme.surfaceElevated, in: Capsule())
                            .buttonStyle(.plain)
                            .disabled(store.continueWatching.isEmpty)
                            .opacity(store.continueWatching.isEmpty ? 0.4 : 1)
                        }

                        Divider().overlay(.white.opacity(0.08))

                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("My List")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("\(store.myList.count) saved titles")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(WatchLyTheme.textMuted)
                            }
                            Spacer()
                            Button("Clear") {
                                withAnimation { store.clearMyList() }
                            }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(WatchLyTheme.surfaceElevated, in: Capsule())
                            .buttonStyle(.plain)
                            .disabled(store.myList.isEmpty)
                            .opacity(store.myList.isEmpty ? 0.4 : 1)
                        }
                    }
                    .padding(20)
                    .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(WatchLyTheme.border, lineWidth: 1)
                    )

                    // Native macOS Keyboard Shortcuts Reference
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Keyboard Shortcuts")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)

                        ForEach(shortcuts, id: \.key) { item in
                            HStack {
                                Text(item.label)
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(WatchLyTheme.textSecondary)
                                Spacer()
                                Text(item.key)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                        }
                    }
                    .padding(20)
                    .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(WatchLyTheme.border, lineWidth: 1)
                    )
                }
                .padding(24)
            }
        }
        .frame(width: 580, height: 660)
        .background(WatchLyTheme.canvas)
        .preferredColorScheme(.dark)
        .onAppear { tokenDraft = tmdb.token }
    }

    private func verifyAndSave() async {
        let clean = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        saving = true
        statusMessage = nil
        defer { saving = false }
        do {
            try await tmdb.validateToken(clean)
            tmdb.token = clean
            statusIsError = false
            statusMessage = "Connected successfully!"
            onTokenUpdated()
            try? await Task.sleep(for: .milliseconds(550))
            dismiss()
        } catch {
            statusIsError = true
            statusMessage = error.localizedDescription
        }
    }
}

// MARK: - Studio-Grade Custom About WatchLy Window

struct WatchLyAboutView: View {
    var body: some View {
        ZStack {
            WatchLyTheme.canvas.ignoresSafeArea()

            // Subtle WatchLy Iridescent Ambient Glow
            ZStack {
                Circle()
                    .fill(Color(red: 0.45, green: 0.25, blue: 0.92).opacity(0.24))
                    .frame(width: 240, height: 240)
                    .blur(radius: 72)
                    .offset(x: -95, y: -90)

                Circle()
                    .fill(WatchLyTheme.netflixRed.opacity(0.18))
                    .frame(width: 210, height: 210)
                    .blur(radius: 72)
                    .offset(x: 105, y: 80)
            }
            .allowsHitTesting(false)

            // Window Drag Surface at Top
            VStack {
                WatchLyWindowDragSurface()
                    .frame(height: 36)
                Spacer()
            }

            VStack(spacing: 0) {
                Spacer().frame(height: 26)

                // Glowing WatchLy App Icon + Animated Snow-Sparkle Aura & Shimmering Wordmark
                WatchLyBrandLockup(
                    iconSize: 82,
                    fontSize: 28,
                    showWordmark: false,
                    showGlow: true,
                    showSnowSparkles: true,
                    showTextShimmer: false
                )
                .padding(.top, 4)

                WatchLyBrandLockup(
                    iconSize: 0,
                    fontSize: 26,
                    showIcon: false,
                    showWordmark: true,
                    showGlow: false,
                    showSnowSparkles: false,
                    showTextShimmer: true
                )
                .padding(.top, 16)

                // Prominent Version Pill: "WatchLy for macOS version 1.00"
                Text("WatchLy for macOS version 1.00")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.90))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(WatchLyTheme.surfaceElevated.opacity(0.9), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                    .padding(.top, 10)

                Text("A native SwiftUI cinema experience crafted for Mac with Apple Liquid Glass.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 300)
                    .padding(.top, 12)

                // Clean Native Tech Badges
                HStack(spacing: 8) {
                    aboutChip("Apple Silicon")
                    aboutChip("SwiftUI")
                    aboutChip("Liquid Glass")
                }
                .padding(.top, 16)

                Spacer()

                Divider()
                    .overlay(.white.opacity(0.09))
                    .padding(.horizontal, 28)

                VStack(spacing: 4) {
                    Text("Copyright © 2026 Febrian Aulia. All rights reserved.")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                    Text("Powered by TMDB API · Not endorsed or certified by TMDB")
                        .font(.system(size: 10.5))
                        .foregroundStyle(WatchLyTheme.textMuted)
                }
                .padding(.vertical, 16)
            }
        }
        .frame(width: 400, height: 376)
        .preferredColorScheme(.dark)
        .background(AboutWindowStyler())
    }

    private func aboutChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.white.opacity(0.75))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(WatchLyTheme.surface, in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.10), lineWidth: 0.8))
    }
}

private struct AboutWindowStyler: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.appearance = NSAppearance(named: .darkAqua)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.standardWindowButton(.miniaturizeButton)?.isHidden = true
            window.standardWindowButton(.zoomButton)?.isHidden = true
            window.isMovableByWindowBackground = true
            window.backgroundColor = NSColor(red: 0.043, green: 0.043, blue: 0.055, alpha: 1.0)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

#if DEBUG
#Preview("WatchLy Mac Onboarding") {
    WatchLyOnboardingView(tmdb: TMDBService(), onConnected: {})
        .frame(width: 1180, height: 760)
        .preferredColorScheme(.dark)
}
#endif
