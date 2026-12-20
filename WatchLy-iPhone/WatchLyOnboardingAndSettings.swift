import SwiftUI

// MARK: - Branded WatchLy First-Launch Onboarding (iPhone-Only, Zero Clipping)

struct WatchLyOnboardingView: View {
    @ObservedObject var tmdb: TMDBService
    let onConnected: () -> Void

    @State private var tokenDraft = ""
    @State private var validating = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 28) {
                Spacer(minLength: 42)

                // WatchLy Hero Logo + Tagline
                VStack(spacing: 14) {
                    WatchLyBrandLockup(iconSize: 58, fontSize: 25, showWordmark: true, showGlow: true)

                    Text("Unlimited cinema,\ncrafted for iPhone.")
                        .font(.system(size: 27, weight: .bold, design: .default))
                        .tracking(-0.6)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Connect your free TMDB Read Access Token to unlock trending movies, series, Indonesian cinema, episodes, and instant streaming.")
                        .font(.system(size: 14.5))
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 8)

                // Frosted Netflix-Style Auth Card (strictly fits iPhone screen width)
                VStack(alignment: .leading, spacing: 16) {
                    Text("TMDB API READ ACCESS TOKEN")
                        .font(.system(size: 11, weight: .heavy))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.66))

                    SecureField("Paste your TMDB token (v4)", text: $tokenDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(WatchLyTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(.white.opacity(0.14), lineWidth: 1)
                        )

                    if let errorMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(WatchLyTheme.netflixRed)
                            Text(errorMessage)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(WatchLyTheme.netflixRed)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Button {
                        Task { await connect() }
                    } label: {
                        HStack(spacing: 9) {
                            if validating {
                                ProgressView().tint(.white).controlSize(.small)
                            }
                            Text(validating ? "Connecting to TMDB..." : "Start Watching on WatchLy")
                                .font(.system(size: 15.5, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            if !validating {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 14, weight: .bold))
                            }
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(WatchLyTheme.netflixRed, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .opacity(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
                    }
                    .buttonStyle(CinemaCardButtonStyle())
                    .disabled(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || validating)

                    VStack(spacing: 8) {
                        Link(destination: URL(string: "https://www.themoviedb.org/settings/api")!) {
                            HStack(spacing: 5) {
                                Text("Get free TMDB token")
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                        }

                        Text("Stored securely on this iPhone")
                            .font(.system(size: 12))
                            .foregroundStyle(WatchLyTheme.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(WatchLyTheme.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.5), radius: 24, y: 10)

                Spacer(minLength: 36)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // Ambient glow strictly inside .background so it NEVER affects layout width
            ZStack {
                WatchLyTheme.canvas
                RadialGradient(
                    colors: [Color(red: 0.56, green: 0.22, blue: 0.90).opacity(0.28), .clear],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 340
                )
                RadialGradient(
                    colors: [WatchLyTheme.netflixRed.opacity(0.20), .clear],
                    center: .bottomTrailing,
                    startRadius: 20,
                    endRadius: 340
                )
            }
            .ignoresSafeArea()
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

// MARK: - WatchLy iPhone Settings Modal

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
                    VStack(alignment: .leading, spacing: 20) {
                        // Brand Header Card (Tap to open About WatchLy)
                        Button {
                            aboutPresented = true
                        } label: {
                            HStack(spacing: 12) {
                                WatchLyBrandLockup(iconSize: 38, fontSize: 16, showWordmark: true, showGlow: true)
                                Spacer(minLength: 8)
                                VStack(alignment: .trailing, spacing: 2.5) {
                                    Text("iPhone Edition")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.88))
                                    Text("v1.10 · About ›")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(WatchLyTheme.textSecondary)
                                    Text("© 2026 Febrian Aulia")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .padding(.top, 1)
                                }
                            }
                            .padding(16)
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
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(.white)
                                Spacer()
                                if !tmdb.token.isEmpty {
                                    Label("Connected", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 11.5, weight: .bold))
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
                                            .font(.system(size: 14, weight: .bold))
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 18)
                                    .frame(height: 42)
                                    .background(WatchLyTheme.netflixRed, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .buttonStyle(CinemaCardButtonStyle())
                                .disabled(saving || tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                                Spacer()

                                Link("Get Token ↗", destination: URL(string: "https://www.themoviedb.org/settings/api")!)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.78))
                            }
                        }
                        .padding(16)
                        .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(WatchLyTheme.border, lineWidth: 1)
                        )

                        // Library & History Management
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Library & Playback")
                                .font(.system(size: 14.5, weight: .bold))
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
                        .padding(16)
                        .background(WatchLyTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(WatchLyTheme.border, lineWidth: 1)
                        )
                    }
                    .padding(16)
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

// MARK: - Studio-Grade About WatchLy Sheet (iPhone Edition)

struct WatchLyAboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            WatchLyTheme.canvas.ignoresSafeArea()

            ZStack {
                Circle()
                    .fill(Color(red: 0.45, green: 0.25, blue: 0.92).opacity(0.24))
                    .frame(width: 240, height: 240)
                    .blur(radius: 74)
                    .offset(x: -90, y: -85)

                Circle()
                    .fill(WatchLyTheme.netflixRed.opacity(0.18))
                    .frame(width: 210, height: 210)
                    .blur(radius: 74)
                    .offset(x: 95, y: 80)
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
                .padding(.top, 16)
                .padding(.horizontal, 16)

                Spacer()

                WatchLyBrandLockup(
                    iconSize: 80,
                    fontSize: 26,
                    showIcon: true,
                    showWordmark: false,
                    showGlow: true,
                    showSnowSparkles: true,
                    showTextShimmer: false
                )

                WatchLyBrandLockup(
                    iconSize: 0,
                    fontSize: 24,
                    showIcon: false,
                    showWordmark: true,
                    showGlow: false,
                    showSnowSparkles: false,
                    showTextShimmer: true
                )
                .padding(.top, 16)

                Text("WatchLy for iPhone version 1.10")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(WatchLyTheme.surfaceElevated.opacity(0.9), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                    .padding(.top, 12)

                Text("A cinema streaming experience crafted for iPhone.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(WatchLyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 300)
                    .padding(.top, 12)

                Spacer()

                Divider()
                    .overlay(.white.opacity(0.09))
                    .padding(.horizontal, 28)

                VStack(spacing: 5) {
                    Text("Copyright © 2026 Febrian Aulia. All rights reserved.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.78))
                    Text("Powered by TMDB API and VidFast · Not endorsed or certified by TMDB")
                        .font(.system(size: 10.5))
                        .foregroundStyle(WatchLyTheme.textMuted)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium])
    }
}

#if DEBUG
#Preview("WatchLy iPhone Onboarding") {
    WatchLyOnboardingView(tmdb: TMDBService(), onConnected: {})
        .preferredColorScheme(.dark)
}
#endif
