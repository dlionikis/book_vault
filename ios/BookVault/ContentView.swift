//
//  ContentView.swift
//  BookVault
//
//  Created by Claude Code on 12/26/25.
//

import SwiftUI

// MARK: - Tab

enum Tab {
    case catalog // All books (was library)
    case browse // Metadata browse
    case search // Keyword search
    case library // User's personal library
    case downloads // Offline downloads (Phase 7)
    case restores // Archive restore requests
    case settings // Settings and account
    case offline // Offline mode placeholder (Phase 8)
}

// MARK: - ContentView

struct ContentView: View {
    @EnvironmentObject var authManager: AuthManager
    @ObservedObject private var networkMonitor = NetworkMonitor.shared
    @ObservedObject private var audioPlayer = AudioPlayerManager.shared
    @ObservedObject private var deepLinkManager = DeepLinkManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLoadedInitialBook = false
    @State private var selectedTab: Tab = .catalog
    @State private var previousOnlineTab: Tab? // Remember tab when going offline

    private var showsOnlineTabs: Bool {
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
            .background(Color(.systemBackground))
        } else if authManager.isAuthenticated || authManager.isOfflineMode {
            TabView(selection: $selectedTab) {
                if showsOnlineTabs {
                    CatalogView()
                        .tabItem {
                            Label("Catalog", systemImage: "books.vertical.fill")
                                .accessibilityIdentifier(A11y.Tab.catalog)
                        }
                        .tag(Tab.catalog)

                    BrowseView()
                        .tabItem {
                            Label("Browse", systemImage: "square.grid.2x2")
                                .accessibilityIdentifier(A11y.Tab.browse)
                        }
                        .tag(Tab.browse)

                    SearchView()
                        .tabItem {
                            Label("Search", systemImage: "magnifyingglass")
                                .accessibilityIdentifier(A11y.Tab.search)
                        }
                        .tag(Tab.search)
                } else {
                    // Offline mode: Replace Catalog/Browse/Search with Offline tab
                    OfflineModeView(selectedTab: $selectedTab)
                        .tabItem {
                            Label("Offline", systemImage: "wifi.slash")
                                .accessibilityIdentifier(A11y.Tab.offline)
                        }
                        .tag(Tab.offline)
                }

                // Always show Library, Downloads, Settings
                LibraryView(selectedTab: $selectedTab)
                    .tabItem {
                        Label("Library", systemImage: "books.vertical")
                            .accessibilityIdentifier(A11y.Tab.library)
                    }
                    .tag(Tab.library)

                DownloadsView()
                    .tabItem {
                        Label("Downloads", systemImage: "arrow.down.circle")
                            .accessibilityIdentifier(A11y.Tab.downloads)
                    }
                    .tag(Tab.downloads)

                if showsOnlineTabs {
                    NavigationStack {
                        RestoreRequestsView()
                    }
                    .tabItem {
                        Label("Restores", systemImage: "clock.arrow.circlepath")
                            .accessibilityIdentifier(A11y.Tab.restores)
                    }
                    .tag(Tab.restores)
                }

                SettingsView()
                    .tabItem {
                        Label("Settings", systemImage: "gearshape")
                            .accessibilityIdentifier(A11y.Tab.settings)
                    }
                    .tag(Tab.settings)
            }
            .onChange(of: showsOnlineTabs, initial: true) { _, online in
                updateTabSelection(online: online)
            }
            .onChange(of: networkMonitor.isConnected, initial: true) { _, connected in
                if connected, authManager.isOfflineMode {
                    Task { await authManager.promoteToOnlineIfPossible() }
                }
            }
            .task {
                // Auto-load most recently played book on first appearance.
                // Suppressed under UI testing so the mini player only appears
                // as a result of playback the test actually started.
                if !UITestEnvironment.shouldSkipInitialBookLoad,
                   !hasLoadedInitialBook, audioPlayer.currentBook == nil {
                    await loadMostRecentlyPlayedBook()
                    hasLoadedInitialBook = true
                }
            }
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

    private func updateTabSelection(online: Bool) {
        if online {
            if selectedTab == .offline {
                selectedTab = previousOnlineTab ?? .catalog
            }
            previousOnlineTab = nil
        } else {
            switch selectedTab {
            case .restores:
                selectedTab = .library
            case .catalog, .browse, .search:
                previousOnlineTab = selectedTab
                selectedTab = .offline
            default:
                break
            }
        }
    }

    private func loadMostRecentlyPlayedBook() async {
        do {
            // Fetch only books in user's library (not all books)
            let libraryBooks = try await LibraryManager.shared.fetchLibraryBooks()
            var booksWithProgress: [(book: Book, progress: UserProgress)] = []

            for libraryBook in libraryBooks {
                let book = libraryBook.asBook
                if let progress = try? await ProgressManager.shared.fetchProgress(for: book.id.uuidString) {
                    // Only include books with position > 0 and last played date
                    if progress.positionSeconds > 0, progress.lastPlayed != nil {
                        booksWithProgress.append((book, progress))
                    }
                }
            }

            // Sort by last played (most recent first)
            booksWithProgress.sort { lhs, rhs in
                guard let lhsDate = lhs.progress.lastPlayed, let rhsDate = rhs.progress.lastPlayed else {
                    return false
                }
                return lhsDate > rhsDate
            }

            // Load the most recent book for mini-player display only (no playback/download)
            if let mostRecent = booksWithProgress.first {
                await MainActor.run {
                    audioPlayer.loadForMiniPlayer(
                        book: mostRecent.book,
                        savedPosition: mostRecent.progress.positionSeconds
                    )
                }
                // loadForMiniPlayer loads chapters itself; no fetch needed here.
            }
        } catch {
            DebugLogger.error("Failed to load most recently played book", error: error)
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthManager.shared)
}
