import SwiftUI

// MARK: - Branded WatchLy First-Launch Onboarding (TMDB Setup)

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

                // Ambient Cinema Glow constrained strictly inside viewport so it NEVER widens the ZStack
                ZStack {
                    Circle()
                        .fill(Color(red: 0.56, green: 0.22, blue: 0.90).opacity(0.22))
                        .frame(width: 460, height: 460)
                        .blur(radius: 120)
                        .offset(x: -geo.size.width * 0.28, y: -geo.size.height * 0.25)

                    Circle()
                        .fill(WatchLyTheme.netflixRed.opacity(0.18))
                        .frame(width: 420, height: 420)
                        .blur(radius: 120)
                        .offset(x: geo.size.width * 0.28, y: geo.size.height * 0.28)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
                .allowsHitTesting(false)
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 34) {
                        Spacer(minLength: max(30, geo.size.height * 0.08))

                        // WatchLy Hero Logo + Tagline
                        VStack(spacing: 18) {
                            WatchLyBrandLockup(iconSize: 74, fontSize: 32, showWordmark: true, showGlow: true)

                            Text("Unlimited cinema, crafted for iPad.")
                                .font(.system(size: min(geo.size.width * 0.042, 34), weight: .bold, design: .default))
                                .tracking(-0.7)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.white)

                            Text("Connect your free TMDB Read Access Token to unlock trending movies, series, Indonesian cinema, episodes, and instant streaming.")
                                .font(.system(size: 16))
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
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.system(size: 15))
                                .foregroundStyle(.white)
                                .padding(18)
                                .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(.white.opacity(0.14), lineWidth: 1)
                                )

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
                                        .font(.system(size: 16.5, weight: .bold))
                                    if !validating {
                                        Image(systemName: "arrow.right")
                                            .font(.system(size: 15, weight: .bold))
                                    }
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(WatchLyTheme.netflixRed, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .opacity(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
                            }
                            .buttonStyle(CinemaCardButtonStyle())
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
                                Text("Stored securely on this device")
                                    .font(.system(size: 12))
                                    .foregroundStyle(WatchLyTheme.textMuted)
                            }
                            .padding(.top, 2)
                        }
                        .padding(geo.size.width < 600 ? 20 : 28)
                        .frame(maxWidth: 560)
                        .background(WatchLyTheme.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(.white.opacity(0.12), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.55), radius: 30, y: 12)

                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 28)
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

// MARK: - WatchLy Settings Modal

struct WatchLySettingsView: View {
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    let onTokenUpdated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var tokenDraft = ""
    @State private var saving = false
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var aboutPresented = false

    var body: some View {
        NavigationStack {
            ZStack {
                WatchLyTheme.canvas.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // Brand Header Card (Tap to open About WatchLy)
                        Button {
                            aboutPresented = true
                        } label: {
                            HStack(spacing: 14) {
                                WatchLyBrandLockup(
                                    iconSize: WatchLyTheme.isPhone ? 40 : 48,
                                    fontSize: WatchLyTheme.isPhone ? 17 : 20,
                                    showWordmark: true,
                                    showGlow: true
                                )
                                Spacer()
                                VStack(alignment: .trailing, spacing: 3) {
                                    Text(WatchLyTheme.editionLabel)
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.88))
                                    Text("v1.10 · About ›")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(WatchLyTheme.textSecondary)
                                    Text("© 2026 Febrian Aulia")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .padding(.top, 1)
                                }
                            }
                            .padding(WatchLyTheme.isPhone ? 16 : 20)
                            .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(WatchLyTheme.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(CinemaCardButtonStyle())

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
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.system(size: 14.5))
                                .padding(14)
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
                                            .font(.system(size: 14.5, weight: .bold))
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 20)
                                    .frame(height: 44)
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
                                .frame(height: 34)
                                .background(WatchLyTheme.surfaceElevated, in: Capsule())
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
                                .frame(height: 34)
                                .background(WatchLyTheme.surfaceElevated, in: Capsule())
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
                    }
                    .padding(WatchLyTheme.isPhone ? 16 : 24)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                }
            }
            .preferredColorScheme(.dark)
            .onAppear { tokenDraft = tmdb.token }
            .sheet(isPresented: $aboutPresented) {
                WatchLyAboutView()
            }
        }
        .presentationDetents([.large])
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

// MARK: - Studio-Grade About WatchLy Sheet (iPad Edition)

struct WatchLyAboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            WatchLyTheme.canvas.ignoresSafeArea()

            ZStack {
                Circle()
                    .fill(Color(red: 0.45, green: 0.25, blue: 0.92).opacity(0.24))
                    .frame(width: 260, height: 260)
                    .blur(radius: 78)
                    .offset(x: -100, y: -90)

                Circle()
                    .fill(WatchLyTheme.netflixRed.opacity(0.18))
                    .frame(width: 230, height: 230)
                    .blur(radius: 78)
                    .offset(x: 105, y: 85)
            }
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 34, height: 34)
                            .background(WatchLyTheme.surfaceElevated, in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                }
                .padding(.top, 18)
                .padding(.horizontal, 18)

                Spacer()

                WatchLyBrandLockup(
                    iconSize: 84,
                    fontSize: 28,
                    showIcon: true,
                    showWordmark: false,
                    showGlow: true,
                    showSnowSparkles: true,
                    showTextShimmer: false
                )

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

                Text("WatchLy for iPad version 1.10")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(WatchLyTheme.surfaceElevated.opacity(0.9), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                    .padding(.top, 12)

                Text("A cinema streaming experience crafted for iPad.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 320)
                    .padding(.top, 12)

                Spacer()

                Divider()
                    .overlay(.white.opacity(0.09))
                    .padding(.horizontal, 32)

                VStack(spacing: 5) {
                    Text("Copyright © 2026 Febrian Aulia. All rights reserved.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                    Text("Powered by TMDB API and VidFast · Not endorsed or certified by TMDB")
                        .font(.system(size: 11))
                        .foregroundStyle(WatchLyTheme.textMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 22)
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium])
    }
}

#if DEBUG
#Preview("WatchLy Onboarding", traits: .landscapeLeft) {
    WatchLyOnboardingView(tmdb: TMDBService(), onConnected: {})
        .preferredColorScheme(.dark)
}
#endif
