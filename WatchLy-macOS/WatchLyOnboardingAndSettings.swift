import SwiftUI

private let tmdbTokenPage = URL(string: "https://www.themoviedb.org/settings/api")!

// MARK: - Form Pieces

/// A labelled single-line field. The label stays visible, so the prompt only has to show the format.
private struct FormField: View {
    let label: String
    let prompt: String
    @Binding var text: String
    var isSecure = false
    var onSubmit: () -> Void = {}

    @FocusState private var isFocused: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)

        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityHidden(true)

            Group {
                if isSecure {
                    SecureField(label, text: $text, prompt: promptText)
                } else {
                    TextField(label, text: $text, prompt: promptText)
                }
            }
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .focused($isFocused)
            .watchLyFont(size: 15, relativeTo: .body)
            .foregroundStyle(WatchLyTheme.textPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(WatchLyTheme.surfaceElevated, in: shape)
            .overlay(
                shape.strokeBorder(
                    isFocused ? WatchLyTheme.focusRing : WatchLyTheme.borderInteractive,
                    lineWidth: isFocused ? 2 : 1
                )
            )
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .onSubmit(onSubmit)
            .accessibilityLabel(label)
        }
    }

    // Verbatim, because a localized string turns an email address or a URL into a blue link
    private var promptText: Text {
        Text(verbatim: prompt).foregroundStyle(WatchLyTheme.textMuted)
    }
}

private struct FormNotice: View {
    let text: String
    let isError: Bool

    var body: some View {
        let color = isError ? WatchLyTheme.accentText : WatchLyTheme.statusSuccess

        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .accessibilityHidden(true)
            Text(verbatim: text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .watchLyFont(size: 14, weight: .medium, relativeTo: .footnote)
        .foregroundStyle(color)
        .accessibilityElement(children: .combine)
    }
}

private struct FormNote: View {
    let text: String

    var body: some View {
        Text(text)
            .watchLyFont(size: 13, relativeTo: .footnote)
            .lineSpacing(2)
            .foregroundStyle(WatchLyTheme.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct TokenPageLink: View {
    var body: some View {
        Link(destination: tmdbTokenPage) {
            Text("Get a free TMDB token")
                .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                .underline()
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(minHeight: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(WatchLyControlStyle())
        .accessibilityHint("Opens themoviedb.org in your browser")
    }
}

// MARK: - Onboarding

private enum OnboardingTab: String, CaseIterable, Identifiable {
    case email = "Sign In with Email"
    case token = "TMDB Token Only"
    var id: String { rawValue }
}

struct WatchLyOnboardingView: View {
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    @ObservedObject var cloudSync: WatchLyCloudSyncService
    let onConnected: () -> Void

    @State private var selectedTab: OnboardingTab = .email
    @State private var tokenDraft = ""
    @State private var validating = false
    @State private var errorMessage: String?

    private var canSubmitToken: Bool {
        !tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !validating
    }

    var body: some View {
        GeometryReader { geo in
            let sidePadding = WatchLyGridMetrics(width: geo.size.width).sidePadding

            VStack(spacing: 0) {
                // Same place as the lockup in the main navigation, so it does not move after connecting
                WatchLyBrandLockup(iconSize: 26, fontSize: 15.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, sidePadding)
                    .frame(height: WatchLyTheme.navHeight)

                ScrollView {
                    VStack(alignment: .leading, spacing: 30) {
                        introduction
                        methodPicker
                        if selectedTab == .email && !cloudSync.isSignedIn {
                            emailForm
                        } else {
                            tokenForm
                        }
                    }
                    .frame(maxWidth: 460, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, sidePadding)
                    .padding(.top, max(20, geo.size.height * 0.07))
                    .padding(.bottom, 56)
                }
            }
        }
        .background(WatchLyTheme.canvas)
        .onAppear {
            if cloudSync.isSignedIn { selectedTab = .token }
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Movies and series, ready to play.")
                .watchLyFont(size: 38, weight: .bold, relativeTo: .largeTitle)
                .tracking(-0.8)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text("Sign in with your WatchLy email to sync Continue Watching and your TMDB token across devices, or connect with a TMDB token only.")
                .watchLyFont(size: 16, relativeTo: .body)
                .lineSpacing(4)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var methodPicker: some View {
        HStack(spacing: 8) {
            ForEach(OnboardingTab.allCases) { tab in
                WatchLyFilterCapsule(title: tab.rawValue, isSelected: selectedTab == tab) {
                    selectedTab = tab
                }
            }
        }
    }

    private var emailForm: some View {
        EmailAuthForm(tmdb: tmdb, store: store, cloudSync: cloudSync) {
            if tmdb.token.isEmpty {
                selectedTab = .token
            } else {
                onConnected()
            }
        }
    }

    private var tokenForm: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let email = cloudSync.signedInEmail {
                FormNotice(
                    text: "Signed in as \(email). Paste your TMDB Read Access Token once to link it to your account across devices.",
                    isError: false
                )
            }

            FormField(
                label: "TMDB Read Access Token",
                prompt: "Paste your token (v4)",
                text: $tokenDraft,
                isSecure: true
            ) {
                if canSubmitToken { Task { await connect() } }
            }

            if let errorMessage {
                FormNotice(text: errorMessage, isError: true)
            }

            WatchLyActionButton(
                title: validating ? "Connecting to TMDB..." : (cloudSync.isSignedIn ? "Link Token & Continue" : "Connect TMDB"),
                isBusy: validating,
                fillsWidth: true,
                height: 46,
                fontSize: 16
            ) {
                Task { await connect() }
            }
            .disabled(!canSubmitToken)

            HStack {
                TokenPageLink()
                Spacer(minLength: 16)
                FormNote(text: "Stored in Apple Keychain on this Mac")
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
            if cloudSync.isSignedIn {
                await cloudSync.pushTMDBToken(clean)
            }
            onConnected()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Email Account

private struct EmailAuthForm: View {
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    @ObservedObject var cloudSync: WatchLyCloudSyncService
    let onAuthenticated: () -> Void

    @State private var isSignUp = false
    @State private var email = ""
    @State private var password = ""
    @State private var urlDraft = ""
    @State private var anonKeyDraft = ""
    @State private var showServerSetup = false
    @State private var formError: String?
    @State private var formInfo: String?

    private var canSubmit: Bool {
        let hasCreds = !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
        let hasServer = !urlDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !anonKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return hasCreds && hasServer && !cloudSync.isAuthenticating
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            FormField(label: "Email", prompt: "you@example.com", text: $email)

            FormField(
                label: "Password",
                prompt: isSignUp ? "Minimum 6 characters" : "Enter your password",
                text: $password,
                isSecure: true
            ) {
                if canSubmit { Task { await submit() } }
            }

            serverSetup

            if let formError { FormNotice(text: formError, isError: true) }
            if let formInfo { FormNotice(text: formInfo, isError: false) }

            WatchLyActionButton(
                title: cloudSync.isAuthenticating ? "Connecting..." : (isSignUp ? "Create Account" : "Sign In & Sync"),
                isBusy: cloudSync.isAuthenticating,
                fillsWidth: true,
                height: 46,
                fontSize: 16
            ) {
                Task { await submit() }
            }
            .disabled(!canSubmit)

            HStack(spacing: 6) {
                Text(isSignUp ? "Already have an account?" : "New to WatchLy?")
                    .foregroundStyle(WatchLyTheme.textMuted)
                Button {
                    isSignUp.toggle()
                    formError = nil
                    formInfo = nil
                } label: {
                    Text(isSignUp ? "Sign in" : "Create an account")
                        .fontWeight(.semibold)
                        .underline()
                        .foregroundStyle(WatchLyTheme.textPrimary)
                        .frame(minHeight: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
            }
            .watchLyFont(size: 14, relativeTo: .subheadline)

            FormNote(text: "Syncs Continue Watching, My List, Likes, and your TMDB token across Mac, iPhone, and iPad.")
        }
        .onAppear {
            urlDraft = cloudSync.projectURL
            anonKeyDraft = cloudSync.anonKey
            showServerSetup = !cloudSync.isConfigured
        }
    }

    private var serverSetup: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                showServerSetup.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: showServerSetup ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 12)
                        .accessibilityHidden(true)
                    Text("Supabase Server Setup")
                        .foregroundStyle(WatchLyTheme.textPrimary)
                    Spacer()
                    Text(cloudSync.isConfigured ? "Configured" : "Required")
                        .foregroundStyle(cloudSync.isConfigured ? WatchLyTheme.statusSuccess : WatchLyTheme.accentText)
                }
                .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(WatchLyControlStyle())
            .accessibilityValue(showServerSetup ? "Expanded" : "Collapsed")

            if showServerSetup {
                FormField(label: "Project URL", prompt: "https://your-project.supabase.co", text: $urlDraft)
                FormField(label: "Publishable or anon key", prompt: "Paste the key", text: $anonKeyDraft, isSecure: true)
                FormNote(text: "Run supabase/schema.sql once in your Supabase project SQL Editor.")
            }
        }
    }

    private func submit() async {
        formError = nil
        formInfo = nil
        cloudSync.saveServerConfig(url: urlDraft, key: anonKeyDraft)
        do {
            if isSignUp {
                let outcome = try await cloudSync.signUp(email: email, password: password, tmdb: tmdb, store: store)
                switch outcome {
                case .signedIn:
                    password = ""
                    onAuthenticated()
                case .confirmationRequired(let registeredEmail):
                    formInfo = "Account created for \(registeredEmail). Check your email to confirm, then sign in."
                    isSignUp = false
                }
            } else {
                try await cloudSync.signIn(email: email, password: password, tmdb: tmdb, store: store)
                password = ""
                onAuthenticated()
            }
        } catch {
            formError = error.localizedDescription
        }
    }
}

// MARK: - Settings Layout

/// One group of settings. A hairline and space separate groups, so nothing needs a box of its own.
private struct SettingsSection<Content: View>: View {
    let title: String
    var status: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .watchLyFont(size: 18, weight: .bold, relativeTo: .title3)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let status {
                    Label(status, systemImage: "checkmark.circle.fill")
                        .watchLyFont(size: 13, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(WatchLyTheme.statusSuccess)
                }
            }
            content()
        }
        .padding(.vertical, 26)
        .overlay(alignment: .bottom) { SettingsHairline() }
    }
}

private struct SettingsHairline: View {
    var body: some View {
        WatchLyTheme.borderSubtle
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

private struct SettingsRow: View {
    let title: String
    let detail: String
    let spokenAction: String
    var buttonTitle = "Clear"
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .watchLyFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                    .foregroundStyle(WatchLyTheme.textPrimary)
                Text(detail)
                    .watchLyFont(size: 13, relativeTo: .footnote)
                    .monospacedDigit()
                    .foregroundStyle(WatchLyTheme.textMuted)
            }
            Spacer(minLength: 0)
            WatchLyActionButton(title: buttonTitle, isPrimary: false, height: 34, action: action)
                .disabled(!isEnabled)
                .accessibilityLabel(spokenAction)
        }
    }
}

/// The first titles of a list as artwork. The last one says how many are left out, and opens the whole list.
private struct ArtworkStrip: View {
    let items: [MediaItem]
    let tmdb: TMDBService
    let width: CGFloat

    @State private var showsAll = false

    var body: some View {
        let slots = width >= 460 ? 4 : 3
        let cell = max(0, (width - CGFloat(slots - 1) * 8) / CGFloat(slots))
        let shown = showsAll ? items : Array(items.prefix(slots))

        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(cell), spacing: 8), count: slots), alignment: .leading, spacing: 8) {
                ForEach(Array(shown.enumerated()), id: \.element.key) { index, item in
                    let isMore = !showsAll && index == slots - 1 && items.count > slots
                    let picture = CardArtwork(item: item, tmdb: tmdb, size: CGSize(width: cell, height: cell * 9 / 16))
                        .overlay {
                            if isMore {
                                Color.black.opacity(0.85)
                                Text("+\(items.count - slots + 1)")
                                    .watchLyFont(size: 20, weight: .bold, relativeTo: .title3)
                                    .foregroundStyle(WatchLyTheme.textPrimary)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: WatchLyRadius.chip, style: .continuous))
                    if isMore {
                        Button { showsAll = true } label: { picture.contentShape(Rectangle()) }
                            .buttonStyle(WatchLyControlStyle(cornerRadius: WatchLyRadius.chip))
                            .accessibilityLabel("Show all \(items.count) titles")
                    } else {
                        // The row above already says what the list is and how long it is
                        picture.accessibilityHidden(true)
                    }
                }
            }
            if showsAll && items.count > slots {
                Button { showsAll = false } label: {
                    Text("Show less")
                        .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textSecondary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
            }
        }
    }
}

private struct SheetCloseButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WatchLyTheme.textPrimary)
                .frame(width: 34, height: 34)
                .background(WatchLyTheme.surfaceElevated, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(WatchLyControlStyle(cornerRadius: 17, hoverBrightness: 0.12))
        .accessibilityLabel(label)
        .keyboardShortcut(.cancelAction)
        .help("Close (Esc)")
        .padding(16)
    }
}

// MARK: - Account Section

private struct AccountSection: View {
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    @ObservedObject var cloudSync: WatchLyCloudSyncService
    let onSyncedTokenChanged: () -> Void

    @State private var confirmSignOut = false

    private var syncStatusText: String {
        if cloudSync.isSyncing {
            return "Syncing with cloud..."
        }
        if let err = cloudSync.syncError {
            return err
        }
        if let last = cloudSync.lastSyncedAt {
            let formatted = RelativeDateTimeFormatter().localizedString(for: last, relativeTo: Date())
            return "Last synced \(formatted)"
        }
        return "Synced across Mac, iPhone, and iPad"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let email = cloudSync.signedInEmail {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: email)
                        .watchLyFont(size: 15, weight: .semibold, relativeTo: .subheadline)
                        .foregroundStyle(WatchLyTheme.textPrimary)
                    Text(syncStatusText)
                        .watchLyFont(size: 13, relativeTo: .footnote)
                        .foregroundStyle(cloudSync.syncError != nil ? WatchLyTheme.accentText : WatchLyTheme.textSecondary)
                }

                HStack(spacing: 10) {
                    WatchLyActionButton(title: cloudSync.isSyncing ? "Syncing..." : "Sync Now", isBusy: cloudSync.isSyncing) {
                        Task { await syncNow() }
                    }
                    .disabled(cloudSync.isSyncing)

                    WatchLyActionButton(title: "Sign Out", isPrimary: false) {
                        confirmSignOut = true
                    }
                }
            } else {
                EmailAuthForm(tmdb: tmdb, store: store, cloudSync: cloudSync, onAuthenticated: onSyncedTokenChanged)
            }
        }
        .alert("Sign Out?", isPresented: $confirmSignOut) {
            Button("Sign Out", role: .destructive) {
                Task { await cloudSync.signOut() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("WatchLy stops syncing on this Mac. Your local library stays on this device.")
        }
    }

    private func syncNow() async {
        let previous = tmdb.token
        await cloudSync.syncAll(tmdb: tmdb, store: store)
        if tmdb.token != previous {
            onSyncedTokenChanged()
        }
    }
}

// MARK: - Settings

struct WatchLySettingsView: View {
    @ObservedObject var tmdb: TMDBService
    @ObservedObject var store: WatchLyStore
    @ObservedObject var cloudSync: WatchLyCloudSyncService
    let onTokenUpdated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var tokenDraft = ""
    @State private var replacesToken = false
    @State private var saving = false
    @State private var statusMessage: String?
    @State private var statusIsError = false
    @State private var confirmClearHistory = false
    @State private var confirmClearWatched = false
    @State private var confirmClearMyList = false
    @State private var confirmClearCache = false
    @State private var cacheSizeLabel = "Calculating..."
    @State private var clearingCache = false

    private let shortcuts: [(key: String, label: String)] = [
        ("⌘F", "Search catalog"),
        ("⌘1 to ⌘5", "Switch Home, Series, Movies, New & Popular, My List"),
        ("⌘R", "Refresh catalog"),
        ("⌘,", "Open Settings"),
        ("Esc", "Close Search, Detail, or Video Player")
    ]

    private let inset: CGFloat = 28

    private var canSave: Bool {
        !saving && !tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header

                    VStack(alignment: .leading, spacing: 0) {
                        librarySection(width: geo.size.width - inset * 2)
                        if !cloudSync.isSignedIn {
                            SettingsSection(title: "Sync Across Devices") { account }
                        }
                        tokenSection
                        storageSection
                        shortcutsSection
                        editionFooter
                    }
                    .padding(.horizontal, inset)
                }
            }
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton(label: "Close Settings") { dismiss() } }
        .frame(minWidth: 520, idealWidth: 560, maxWidth: 620, minHeight: 480, idealHeight: 600, maxHeight: 640)
        .background(WatchLyTheme.surface)
        .preferredColorScheme(.dark)
        .task {
            cacheSizeLabel = await WatchLyStorageManager.formattedDiskCacheSize()
        }
        .alert("Clear Cached Data?", isPresented: $confirmClearCache) {
            Button("Clear Cache", role: .destructive) {
                Task {
                    clearingCache = true
                    await WatchLyStorageManager.clearAllCaches()
                    cacheSizeLabel = await WatchLyStorageManager.formattedDiskCacheSize()
                    clearingCache = false
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clears cached posters and temporary web player data. Your TMDB token, Continue Watching, and My List stay intact.")
        }
        .alert("Clear Continue Watching?", isPresented: $confirmClearHistory) {
            Button("Clear History", role: .destructive) {
                withAnimation { store.clearContinueWatching() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(titleCount(store.continueWatching.filter { !$0.isFinished }.count)) from Continue Watching.")
        }
        .alert("Clear Watch History?", isPresented: $confirmClearWatched) {
            Button("Clear History", role: .destructive) {
                withAnimation { store.clearContinueWatching(finished: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(titleCount(store.continueWatching.filter(\.isFinished).count)) from Watch History.")
        }
        .alert("Clear My List?", isPresented: $confirmClearMyList) {
            Button("Clear My List", role: .destructive) {
                withAnimation { store.clearMyList() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(titleCount(store.myList.count)) from My List.")
        }
    }

    private func titleCount(_ count: Int) -> String {
        "\(count) \(count == 1 ? "title" : "titles")"
    }

    private var account: some View {
        AccountSection(tmdb: tmdb, store: store, cloudSync: cloudSync, onSyncedTokenChanged: onTokenUpdated)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            WatchLyBrandLockup(iconSize: 40, fontSize: 30)
                .padding(.bottom, 20)
            Text("Settings")
                .watchLyFont(size: 32, weight: .bold, relativeTo: .largeTitle)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if cloudSync.isSignedIn {
                account
            } else {
                Text("Sign in to sync your library.")
                    .watchLyFont(size: 15, relativeTo: .subheadline)
                    .foregroundStyle(WatchLyTheme.textSecondary)
            }
        }
        .padding(.horizontal, inset)
        .padding(.top, 28)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WatchLyTheme.surfaceElevated)
    }

    private func librarySection(width: CGFloat) -> some View {
        SettingsSection(title: "Your Library") {
            let watching = store.continueWatching.filter { !$0.isFinished }
            let watched = store.continueWatching.filter(\.isFinished)
            SettingsRow(
                title: "Continue Watching",
                detail: watching.isEmpty ? "Titles you start appear here" : titleCount(watching.count),
                spokenAction: "Clear Continue Watching",
                isEnabled: !watching.isEmpty
            ) {
                confirmClearHistory = true
            }
            if !watching.isEmpty {
                ArtworkStrip(items: watching.map(\.item), tmdb: tmdb, width: width)
                    .padding(.bottom, 10)
            }
            SettingsRow(
                title: "Watch History",
                detail: watched.isEmpty ? "Films you finish appear here" : titleCount(watched.count),
                spokenAction: "Clear Watch History",
                isEnabled: !watched.isEmpty
            ) {
                confirmClearWatched = true
            }
            if !watched.isEmpty {
                ArtworkStrip(items: watched.map(\.item), tmdb: tmdb, width: width)
                    .padding(.bottom, 10)
            }
            SettingsRow(
                title: "My List",
                detail: store.myList.isEmpty ? "Titles you save appear here" : titleCount(store.myList.count),
                spokenAction: "Clear My List",
                isEnabled: !store.myList.isEmpty
            ) {
                confirmClearMyList = true
            }
            if !store.myList.isEmpty {
                ArtworkStrip(items: store.myList, tmdb: tmdb, width: width)
            }
        }
    }

    private var tokenSection: some View {
        SettingsSection(title: "TMDB Catalog", status: tmdb.token.isEmpty ? nil : "Connected") {
            if tmdb.token.isEmpty || replacesToken {
                FormField(
                    label: "TMDB Read Access Token",
                    prompt: "Paste your token (v4)",
                    text: $tokenDraft,
                    isSecure: true
                ) {
                    if canSave { Task { await verifyAndSave() } }
                }
                if let statusMessage {
                    FormNotice(text: statusMessage, isError: statusIsError)
                }
                HStack(spacing: 10) {
                    WatchLyActionButton(title: saving ? "Verifying..." : "Save & Connect", isBusy: saving, height: 40) {
                        Task { await verifyAndSave() }
                    }
                    .disabled(!canSave)
                    if !tmdb.token.isEmpty {
                        WatchLyActionButton(title: "Cancel", isPrimary: false, height: 40) {
                            tokenDraft = ""
                            statusMessage = nil
                            replacesToken = false
                        }
                        .disabled(saving)
                    }
                }
                TokenPageLink()
            } else {
                SettingsRow(
                    title: "Read Access Token",
                    detail: tmdb.isStoredInKeychain
                        ? "Saved in Apple Keychain on this Mac." : "Saved on this Mac.",
                    spokenAction: "Replace the TMDB token",
                    buttonTitle: "Replace",
                    isEnabled: true
                ) {
                    replacesToken = true
                }
            }
        }
    }

    private var storageSection: some View {
        SettingsSection(title: "Storage") {
            SettingsRow(
                title: "Cached Posters",
                detail: clearingCache ? "Clearing cache..." : cacheSizeLabel,
                spokenAction: "Clear cached posters and temporary player data",
                buttonTitle: clearingCache ? "Clearing" : "Clear",
                isEnabled: !clearingCache
            ) {
                confirmClearCache = true
            }
        }
    }

    private var shortcutsSection: some View {
        SettingsSection(title: "Keyboard Shortcuts") {
            VStack(spacing: 12) {
                ForEach(shortcuts, id: \.key) { item in
                    HStack(spacing: 16) {
                        Text(item.label)
                            .watchLyFont(size: 14, relativeTo: .subheadline)
                            .foregroundStyle(WatchLyTheme.textSecondary)
                        Spacer(minLength: 0)
                        Text(item.key)
                            .watchLyFont(size: 13, weight: .semibold, relativeTo: .caption)
                            .foregroundStyle(WatchLyTheme.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                WatchLyTheme.surfaceSelected,
                                in: RoundedRectangle(cornerRadius: WatchLyRadius.control, style: .continuous)
                            )
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var editionFooter: some View {
        HStack {
            WatchLyBrandLockup(iconSize: 34, fontSize: 17)
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(WatchLyTheme.editionLabel), version 1.29")
                    .foregroundStyle(WatchLyTheme.textSecondary)
                Text("© 2026 Febrian Aulia")
                    .foregroundStyle(WatchLyTheme.textMuted)
            }
            .watchLyFont(size: 13, relativeTo: .footnote)
        }
        .padding(.vertical, 26)
    }

    private func verifyAndSave() async {
        let clean = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        saving = true
        statusMessage = nil
        defer { saving = false }
        do {
            try await tmdb.validateToken(clean)
            tmdb.token = clean
            if cloudSync.isSignedIn {
                await cloudSync.pushTMDBToken(clean)
            }
            statusIsError = false
            statusMessage = cloudSync.isSignedIn ? "Token saved and synced to your account." : "Token saved and verified."
            onTokenUpdated()
            try? await Task.sleep(for: .milliseconds(550))
            dismiss()
        } catch {
            statusIsError = true
            statusMessage = error.localizedDescription
        }
    }
}

// MARK: - About

struct WatchLyAboutView: View {
    @ObservedObject var store: WatchLyStore
    @ObservedObject var cloudSync: WatchLyCloudSyncService

    @Environment(\.dismiss) private var dismiss

    private let links: [(title: String, detail: String, url: URL)] = [
        ("Source code", "github.com/febrianaulia/WatchLy", URL(string: "https://github.com/febrianaulia/WatchLy")!),
        ("Report a problem", "Opens GitHub Issues", URL(string: "https://github.com/febrianaulia/WatchLy/issues")!),
        ("The Movie Database", "themoviedb.org", URL(string: "https://www.themoviedb.org")!)
    ]

    var body: some View {
        VStack(spacing: 0) {
            WatchLyBrandLockup(iconSize: 78, showWordmark: false)
                .padding(.top, 38)

            WatchLyBrandLockup(fontSize: 24, showIcon: false)
                .padding(.top, 14)

            Text("WatchLy for macOS, version 1.29")
                .watchLyFont(size: 14, weight: .semibold, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textPrimary)
                .padding(.top, 10)

            Text("Native TMDB catalog and stream viewer for Mac.")
                .watchLyFont(size: 13, relativeTo: .subheadline)
                .foregroundStyle(WatchLyTheme.textSecondary)
                .padding(.top, 5)

            VStack(spacing: 20) {
                library
                facts
                linkList
            }
            .padding(.horizontal, 32)
            .padding(.top, 24)
            .padding(.bottom, 16)

            VStack(spacing: 5) {
                Text("Copyright © 2026 Febrian Aulia. All rights reserved.")
                    .foregroundStyle(WatchLyTheme.textSecondary)
                Text("Powered by TMDB API and VidFast.\nNot endorsed or certified by TMDB.")
                    .foregroundStyle(WatchLyTheme.textMuted)
            }
            .watchLyFont(size: 11.5, relativeTo: .footnote)
            .multilineTextAlignment(.center)
            .padding(20)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .top) { SettingsHairline() }
        }
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .background(WatchLyTheme.canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .background(AboutWindowStyler())
        .background {
            Button("") { dismiss() }
                .keyboardShortcut(.escape, modifiers: [])
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
    }

    private var library: some View {
        HStack(alignment: .top, spacing: 8) {
            count(store.continueWatching.filter { !$0.isFinished }.count, "In progress")
            count(store.myList.count, "On My List")
            count(store.likedKeys.count, "Liked")
        }
    }

    private func count(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .watchLyFont(size: 26, weight: .bold, relativeTo: .title)
                .monospacedDigit()
                .foregroundStyle(WatchLyTheme.textPrimary)
            Text(label)
                .watchLyFont(size: 12, relativeTo: .footnote)
                .foregroundStyle(WatchLyTheme.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var facts: some View {
        VStack(spacing: 0) {
            fact("Catalog", "TMDB")
            fact("Playback", "VidFast")
            fact("Sync", cloudSync.isSignedIn ? "On" : "Off")
            fact("Requires", "macOS 14 or later")
        }
        .overlay(alignment: .top) { SettingsHairline() }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(spacing: 16) {
            Text(label).foregroundStyle(WatchLyTheme.textMuted)
            Spacer(minLength: 0)
            Text(value).foregroundStyle(WatchLyTheme.textPrimary)
        }
        .watchLyFont(size: 13.5, relativeTo: .subheadline)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { SettingsHairline() }
        .accessibilityElement(children: .combine)
    }

    private var linkList: some View {
        VStack(spacing: 0) {
            ForEach(links, id: \.title) { link in
                Link(destination: link.url) {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(link.title)
                                .watchLyFont(size: 13.5, weight: .semibold, relativeTo: .subheadline)
                                .foregroundStyle(WatchLyTheme.textPrimary)
                            Text(verbatim: link.detail)
                                .watchLyFont(size: 12, relativeTo: .footnote)
                                .foregroundStyle(WatchLyTheme.textMuted)
                        }
                        Spacer(minLength: 0)
                        // Marks a row that leaves the app
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WatchLyTheme.textMuted)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(WatchLyControlStyle())
                .accessibilityHint("Opens in your browser")
            }
        }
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
            window.backgroundColor = WatchLyTheme.windowBackground
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

#if DEBUG
#Preview("WatchLy Mac Onboarding") {
    WatchLyOnboardingView(tmdb: TMDBService(), store: WatchLyStore(), cloudSync: WatchLyCloudSyncService(), onConnected: {})
        .frame(width: 1180, height: 760)
        .preferredColorScheme(.dark)
}
#endif
