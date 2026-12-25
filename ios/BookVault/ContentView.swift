//
//  ContentView.swift
//  BookVault
//
//  Created by Claude Code on 12/26/25.
//

import SwiftUI

// MARK: - Tab

enum Tab {
    case catalog, library, downloads, settings
}

// MARK: - ContentView

struct ContentView: View {
    @EnvironmentObject var authManager: AuthManager
    @ObservedObject private var networkMonitor = NetworkMonitor.shared
    @ObservedObject private var playbackSettings = PlaybackSettings.shared
    @ObservedObject private var audioPlayer = AudioPlayerManager.shared
    @ObservedObject private var deepLinkManager = DeepLinkManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var initialBookReader: UUID?
    @State private var selectedTab: Tab = .library

    private struct StartupSession: Equatable {
        let reader: UUID?
        let online: Bool
    }

    private var online: Bool {
        networkMonitor.isConnected && !authManager.isOfflineMode
    }

    /// Identifiable wrapper so a book id can drive `.sheet(item:)`.
    private struct DeepLinkedBook: Identifiable { let id: String }

    /// The book to present from a push-notification tap (drives the sheet below).
    private var deepLinkedBook: Binding<DeepLinkedBook?> {
        Binding(
            get: {
                if case let .book(id) = deepLinkManager.pendingDeepLink { return DeepLinkedBook(id: id) }
                return nil
            },
            set: { newValue in
                if newValue == nil { deepLinkManager.consume() }
            }
        )
    }

    var body: some View {
        if authManager.isRestoringSession {
            // Show loading state while restoring session from keychain
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                Text("Loading...")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .paletteScreen()
        } else if authManager.isAuthenticated || authManager.isOfflineMode {
            TabView(selection: $selectedTab) {
                NavigationStack {
                    Group {
                        if online {
                            CatalogView()
                        } else {
                            OfflineModeView(selectedTab: $selectedTab)
                        }
                    }
                    .navigationDestination(for: CatalogRoute.self) { route in
                        switch route {
                        case .search: SearchView(online: online, selectedTab: $selectedTab)
                        }
                    }
                }
                .tabItem {
                    Label("Catalog", systemImage: "books.vertical.fill")
                        .accessibilityIdentifier(A11y.Tab.catalog)
                }
                .tag(Tab.catalog)

                LibraryView(selectedTab: $selectedTab)
                    .tabItem {
                        Label("Library", systemImage: "books.vertical")
                            .accessibilityIdentifier(A11y.Tab.library)
                    }
                    .tag(Tab.library)

                DownloadsView(online: online)
                    .tabItem {
                        Label("Downloads", systemImage: "arrow.down.circle")
                            .accessibilityIdentifier(A11y.Tab.downloads)
                    }
                    .tag(Tab.downloads)

                NavigationStack {
                    SettingsView()
                }
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                        .accessibilityIdentifier(A11y.Tab.settings)
                }
                .tag(Tab.settings)
            }
            .miniPlayerTabAccessory(isVisible: playbackSettings.showsMiniPlayer && audioPlayer.currentBook != nil)
            .onChange(of: networkMonitor.isConnected, initial: true) { _, connected in
                if connected, authManager.isOfflineMode {
                    Task { await authManager.promoteToOnlineIfPossible() }
                }
            }
            .task(id: StartupSession(reader: authManager.currentUser?.id, online: online)) {
                guard !UITestEnvironment.shouldSkipInitialBookLoad,
                      let reader = authManager.currentUser?.id, initialBookReader != reader else { return }
                if audioPlayer.currentBook == nil { await loadMostRecentlyPlayedBook() }
                guard !Task.isCancelled, authManager.currentUser?.id == reader else { return }
                // Retry an empty offline launch on reconnect. Once restored, the
                // reader can stop the player without a network change reopening it.
                if audioPlayer.currentBook != nil || online { initialBookReader = reader }
            }
            .onDisappear { initialBookReader = nil }
            .animation(
                reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8),
                value: audioPlayer.currentBook != nil
            )
            // Keeps the tab bar and mini bar pinned when the keyboard shows,
            // rather than being lifted with it (L7).
            .ignoresSafeArea(.keyboard)
            // Phase 7b: request push authorization once authenticated so the
            // backend can notify us when a restore completes.
            .task {
                await NotificationRegistrar.shared.requestAuthorizationAndRegister()
            }
            // Phase 7b: a restore-complete notification tap opens the book here,
            // regardless of the current tab.
            .sheet(item: deepLinkedBook) { boxed in
                NavigationStack {
                    BookDetailLoader(bookId: boxed.id)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Done") { deepLinkManager.consume() }
                            }
                        }
                }
            }
        } else {
            // User is not logged in - show login screen
            LoginView()
        }
    }

    private func loadMostRecentlyPlayedBook() async {
        guard let reader = authManager.currentUser?.id else { return }
        do {
            let recent = try await LibraryManager.shared.mostRecentlyPlayed(online: online)
            guard !Task.isCancelled, authManager.currentUser?.id == reader,
                  audioPlayer.currentBook == nil, let recent else { return }
            audioPlayer.loadForMiniPlayer(book: recent.book, savedPosition: recent.position)
        } catch is CancellationError {
            return
        } catch {
            DebugLogger.error("Failed to load most recently played book", error: error)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthManager.shared)
}
