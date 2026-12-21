//
//  BrowseView.swift
//  BookVault
//
//  Created by Claude Code on 12/28/25.
//

import SwiftUI

// MARK: - BrowseView

/// Main browse screen with a row per metadata category.
///
/// Series is deliberately absent: browsing all series lives on the Catalog's
/// Books/Series toggle instead (requirements Q6).
struct BrowseView: View {
    @ObservedObject private var searchManager = SearchManager.shared

    @State private var authorsCount: Int = 0
    @State private var narratorsCount: Int = 0
    @State private var categoriesCount: Int = 0
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                NavigationLink(destination: RecentlyAddedView()) {
                    Label("Recently Added", systemImage: "clock")
                        .font(.headline)
                        .foregroundStyle(PaletteColor.primaryText)
                        .padding(.vertical, 8)
                }
                .paletteListRow()

                if isLoading {
                    ProgressView("Loading browse categories...")
                        .paletteListRow()
                } else if let error = errorMessage {
                    Text(error)
                        .foregroundStyle(PaletteColor.secondaryText)
                        .paletteListRow()
                    Button("Retry Browse Categories") {
                        Task { await loadCounts() }
                    }
                    .paletteListRow()
                } else {
                    BrowseCategoryRow(
                        title: "Authors",
                        icon: "person.fill",
                        count: authorsCount,
                        destination: AnyView(AuthorListView())
                    )

                    BrowseCategoryRow(
                        title: "Narrators",
                        icon: "mic.fill",
                        count: narratorsCount,
                        destination: AnyView(NarratorListView())
                    )

                    BrowseCategoryRow(
                        title: "Categories",
                        icon: "tag.fill",
                        count: categoriesCount,
                        destination: AnyView(CategoryListView())
                    )
                }
            }
            .listStyle(.insetGrouped)
            .refreshable { await loadCounts() }
            .miniPlayerInset()
            .paletteScreen()
            .navigationTitle("Browse")
            .navigationBarTitleDisplayMode(.large)
            .task {
                await loadCounts()
            }
        }
    }

    /// Loads the count for each browse category
    private func loadCounts() async {
        isLoading = true
        errorMessage = nil

        do {
            // Fetch first page of each category to get total counts
            async let authorsResponse = searchManager.fetchAuthors(page: 1, limit: 1)
            async let narratorsResponse = searchManager.fetchNarrators(page: 1, limit: 1)
            async let categoriesResponse = searchManager.fetchCategories(page: 1, limit: 1)

            let (authors, narrators, categories) = try await (
                authorsResponse,
                narratorsResponse,
                categoriesResponse
            )

            authorsCount = authors.pagination.total
            narratorsCount = narrators.pagination.total
            categoriesCount = categories.pagination.total

            DebugLogger
                .info(
                    "Browse counts loaded - Authors: \(authorsCount), Narrators: \(narratorsCount), Categories: \(categoriesCount)"
                )
        } catch {
            DebugLogger.error("Failed to load browse counts", error: error)
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}

// MARK: - BrowseCategoryRow

/// Row for a browse category with count and navigation
private struct BrowseCategoryRow: View {
    @Environment(\.bookPalette) private var palette
    let title: String
    let icon: String
    let count: Int
    let destination: AnyView

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 32))
                    .foregroundColor(palette.accent)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)

                    Text("\(count) \(title.lowercased())")
                        .font(.subheadline)
                        .foregroundStyle(PaletteColor.secondaryText)
                }

                Spacer()
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(title), \(count) \(title.lowercased())")
        .accessibilityHint("Tap to browse \(title.lowercased())")
        .paletteListRow()
    }
}

// MARK: - RecentlyAddedView

private struct RecentlyAddedView: View {
    @StateObject private var model = RecentlyAddedViewModel()

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 150, maximum: 200), spacing: 16, alignment: .top)],
                spacing: 20
            ) {
                ForEach(model.books, id: \.id) { book in
                    NavigationLink(destination: BookDetailView(book: book)) {
                        BookGridItem(book: book)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(A11y.bookCell(book.id.uuidString))
                }
            }

            if model.isLoading {
                ProgressView("Loading books...")
            } else if let error = model.errorMessage {
                Text(error)
                    .foregroundStyle(PaletteColor.secondaryText)
                    .multilineTextAlignment(.center)
                Button("Try Again") { Task { await model.retry() } }
            } else if model.books.isEmpty {
                Text("No books in the catalog")
                    .foregroundStyle(PaletteColor.secondaryText)
            } else if model.nextPage != nil {
                Button("Load More Books") { Task { await model.loadMore() } }
            }
        }
        .padding(.horizontal)
        .miniPlayerInset()
        .paletteScreen()
        .navigationTitle("Recently Added")
        .task {
            if model.books.isEmpty { await model.refresh() }
        }
        .refreshable { await model.refresh() }
    }
}

// MARK: - RecentlyAddedViewModel

@MainActor
final class RecentlyAddedViewModel: ObservableObject {
    @Published private(set) var books: [Book] = []
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?
    @Published private(set) var nextPage: Int?

    private let apiClient: any APIClientProtocol
    private let sort = "recentlyAdded"
    private var requestID = UUID()
    private var retryPage = 1

    init(apiClient: any APIClientProtocol = APIClient.shared) {
        self.apiClient = apiClient
    }

    func refresh() async {
        await load(page: 1)
    }

    func loadMore() async {
        guard !isLoading, let nextPage else { return }
        await load(page: nextPage)
    }

    func retry() async {
        guard !isLoading else { return }
        await load(page: retryPage)
    }

    private func load(page: Int) async {
        // A pull-to-refresh can supersede an in-flight page request.
        let id = UUID()
        requestID = id
        isLoading = true
        errorMessage = nil
        retryPage = page
        defer {
            if requestID == id {
                isLoading = false
            }
        }

        do {
            let response = try await apiClient.fetchBooks(page: page, limit: 20, sortBy: sort)
            guard requestID == id else { return }

            // Older servers ignore sort and return a successful alphabetical page.
            guard response.appliedSort == sort else {
                books = []
                nextPage = nil
                retryPage = 1
                errorMessage = "Update the BookVault server to browse recently added books."
                return
            }

            if page == 1 {
                books = response.books
            } else {
                // A new import can shift a book onto the following offset-based page.
                let loadedIDs = Set(books.map(\.id))
                books += response.books.filter { !loadedIDs.contains($0.id) }
            }
            nextPage = page < response.pagination.pages ? page + 1 : nil
        } catch {
            guard requestID == id, !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Previews

#Preview("Browse View") {
    BrowseView()
}

#Preview("Browse View (Dark)") {
    BrowseView()
        .preferredColorScheme(.dark)
}
