//
//  BookDetailLoader.swift
//  BookVault
//
//  Created by Claude Code on 12/28/25.
//

import SwiftUI

// MARK: - BookDetailLoader

/// Wrapper view that loads a book by ID and displays BookDetailView
struct BookDetailLoader: View {
    let bookId: String

    @State private var book: Book?
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            if isLoading {
                ProgressView("Loading book...")
                    .accessibilityLabel("Loading book details")
            } else if let error = errorMessage {
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 48))
                        .foregroundColor(.orange)

                    Text("Failed to Load Book")
                        .font(.headline)

                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(PaletteColor.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    Button("Try Again") {
                        Task {
                            await loadBook()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding()
            } else if let book {
                BookDetailView(book: book)
            }
        }
        .paletteScreen()
        .navigationTitle("Book Details")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadBook()
        }
    }

    private func loadBook() async {
        isLoading = true
        errorMessage = nil

        do {
            guard let uuid = UUID(uuidString: bookId) else {
                throw APIError.invalidURL
            }

            let fetchedBook = try await Self.resolve(
                id: uuid,
                online: NetworkMonitor.shared.isConnected && !AuthManager.shared.isOfflineMode,
                api: APIClient.shared,
                cache: LibraryCacheManager.shared
            )
            book = fetchedBook
            DebugLogger.info("Loaded book: \(fetchedBook.title)")
        } catch {
            DebugLogger.error("Failed to load book", error: error)
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    /// A transport failure can arrive before the path monitor reports the disconnect.
    /// Authorization failures and books removed from the catalog must still surface.
    static func resolve(id: UUID, online: Bool, api: any APIClientProtocol, cache: any LibraryCaching) async throws -> Book {
        if online {
            do {
                return try await api.fetchBook(id: id)
            } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost].contains(error.code) {
                // Fall through to the same account-scoped cache used at offline launch.
            }
        }
        guard let cached = cache.loadLibrary()?.first(where: { $0.id == id }) else {
            throw OfflineDetailError.unavailable
        }
        return cached.asBook
    }

    private enum OfflineDetailError: LocalizedError {
        case unavailable

        var errorDescription: String? { "This book’s details are unavailable offline." }
    }
}

// MARK: - Previews

#Preview {
    NavigationStack {
        BookDetailLoader(bookId: "00000000-0000-0000-0000-000000000000")
    }
}
