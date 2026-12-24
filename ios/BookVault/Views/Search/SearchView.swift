//
//  SearchView.swift
//  BookVault
//
//  Created by Claude Code on 12/28/25.
//

import SwiftUI

// MARK: - SearchView

/// Main search screen with autocomplete suggestions and results
struct SearchView: View {
    @Environment(\.bookPalette) private var palette
    @State private var search = SearchSession()
    @FocusState private var isSearchFieldFocused: Bool

    let online: Bool
    @Binding var selectedTab: Tab

    private let columns = [
        GridItem(.adaptive(minimum: 150, maximum: 200), spacing: 16, alignment: .top)
    ]

    var body: some View {
        if online {
            onlineSearch
        } else {
            OfflineModeView(selectedTab: $selectedTab, explanation: "Searching the catalog requires an internet connection.")
        }
    }

    private var onlineSearch: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search bar
                HStack(spacing: 12) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(PaletteColor.secondaryText)

                        TextField("Search audiobooks...", text: Binding(get: { search.text }, set: { search.edit($0) }))
                            .textFieldStyle(.plain)
                            .focused($isSearchFieldFocused)
                            .autocapitalization(.none)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .onSubmit {
                                search.submit()
                            }
                            .accessibilityLabel("Search audiobooks")

                        if !search.text.isEmpty {
                            Button {
                                search.edit("")
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(PaletteColor.secondaryText)
                            }
                            .accessibilityLabel("Clear search")
                        }
                    }
                    .padding(10)
                    .background(PaletteColor.surface)
                    .cornerRadius(10)

                    if !search.text.isEmpty {
                        Button("Cancel") {
                            search.edit("")
                            isSearchFieldFocused = false
                        }
                    }
                }
                .padding()

                Divider()

                // Content area
                ScrollView {
                    if search.isLoadingResults, search.results == nil {
                        // Loading state
                        ProgressView("Searching...")
                            .padding(.top, 100)
                            .accessibilityLabel("Searching for books")
                    } else if let error = search.errorMessage, search.results == nil {
                        // Error state
                        VStack(spacing: 16) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 48))
                                .foregroundColor(.orange)

                            Text("Search Error")
                                .font(.headline)

                            Text(error)
                                .font(.subheadline)
                                .foregroundStyle(PaletteColor.secondaryText)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)

                            Button("Try Again") {
                                search.submit()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding()
                    } else if let results = search.results {
                        // Search results
                        searchResultsView(results)
                    } else if !search.text.isEmpty, let suggestions = search.suggestions {
                        // Suggestions while typing
                        suggestionsView(suggestions)
                    } else {
                        // Empty state
                        emptyStateView
                    }
                }
            }
            .miniPlayerInset()
            .paletteScreen()
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task(id: search.request) { [request = search.request] in
            if let request { await load(request) }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            isSearchFieldFocused = true
        }
    }

    // MARK: - Suggestions View

    @ViewBuilder
    private func suggestionsView(_ suggestions: GetSearchSuggestions200Response) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Books suggestions
            if !suggestions.books.isEmpty {
                suggestionSection(
                    title: "Books",
                    icon: "book.fill",
                    items: suggestions.books,
                    itemText: { $0.title },
                    destination: { BookDetailLoader(bookId: $0.id.uuidString) }
                )
            }

            // Authors suggestions
            if !suggestions.authors.isEmpty {
                suggestionSection(
                    title: "Authors",
                    icon: "person.fill",
                    items: suggestions.authors,
                    itemText: { $0.name },
                    destination: { AuthorDetailView(authorId: $0.id.uuidString) }
                )
            }

            // Narrators suggestions
            if !suggestions.narrators.isEmpty {
                suggestionSection(
                    title: "Narrators",
                    icon: "mic.fill",
                    items: suggestions.narrators,
                    itemText: { $0.name },
                    destination: { NarratorDetailView(narratorId: $0.id.uuidString) }
                )
            }
        }
        .padding(.vertical)
    }

    /// Generic suggestion section component
    @ViewBuilder
    private func suggestionSection<Item: Identifiable>(
        title: String,
        icon: String,
        items: [Item],
        itemText: @escaping (Item) -> String,
        destination: @escaping (Item) -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .padding(.horizontal)

            ForEach(items) { item in
                NavigationLink(destination: destination(item)) {
                    HStack(spacing: 12) {
                        Image(systemName: icon)
                            .foregroundColor(palette.accent)
                            .frame(width: 24)

                        Text(itemText(item))
                            .font(.body)
                            .lineLimit(1)

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(PaletteColor.secondaryText)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title.dropLast()): \(itemText(item))")
            }
        }
    }

    // MARK: - Search Results View

    @ViewBuilder
    private func searchResultsView(_ results: SearchAll200Response) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if results.results.isEmpty {
                // No results
                VStack(spacing: 16) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 48))
                        .foregroundStyle(PaletteColor.secondaryText)

                    Text("No Books Found")
                        .font(.headline)

                    Text("No results found for '\(search.text)'")
                        .font(.subheadline)
                        .foregroundStyle(PaletteColor.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(results.pagination.total) results for '\(search.text)'")
                        .font(.subheadline)
                        .foregroundStyle(PaletteColor.secondaryText)
                        .padding(.horizontal)

                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(results.results, id: \.id) { book in
                            NavigationLink(destination: BookDetailView(book: book)) {
                                BookGridItem(book: book)
                            }
                            .buttonStyle(.plain)
                        }

                        // Load more indicator
                        if results.pagination.page < results.pagination.pages {
                            if search.errorMessage != nil {
                                Button("Retry loading more results") { search.loadNextPage() }
                            } else {
                                ProgressView()
                                    .gridCellColumns(columns.count)
                                    .id(results.pagination.page)
                                    .onAppear { search.loadNextPage() }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
        }
    }

    // MARK: - Empty State View

    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            if !isSearchFieldFocused {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 60))
                    .foregroundStyle(PaletteColor.secondaryText)

                VStack(spacing: 8) {
                    Text("Search Your Library")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text("Find books by title, author, narrator, or series")
                        .font(.subheadline)
                        .foregroundStyle(PaletteColor.secondaryText)
                        .multilineTextAlignment(.center)
                }

                Divider()
                    .padding(.horizontal, 40)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Browse by category:")
                    .font(.headline)

                NavigationLink(destination: RecentlyAddedView()) {
                    browseShortcut(icon: "clock", title: "Recently Added")
                }

                NavigationLink(destination: AuthorListView()) {
                    browseShortcut(icon: "person.fill", title: "Authors")
                }

                NavigationLink(destination: NarratorListView()) {
                    browseShortcut(icon: "mic.fill", title: "Narrators")
                }

                NavigationLink(destination: CategoryListView()) {
                    browseShortcut(icon: "tag.fill", title: "Categories")
                }
            }
            .padding(.horizontal, 40)
        }
        .padding(.top, isSearchFieldFocused ? 16 : 60)
    }

    @ViewBuilder
    private func browseShortcut(icon: String, title: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(palette.accent)
                .frame(width: 24)

            Text(title)
                .font(.body)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(PaletteColor.secondaryText)
        }
        .padding()
        .background(PaletteColor.surface)
        .cornerRadius(10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }

    // MARK: - Search Actions

    private func load(_ request: SearchSession.Request) async {
        do {
            switch request.kind {
            case .suggestions:
                try await Task.sleep(for: .milliseconds(300))
                let response = try await SearchManager.shared.getSearchSuggestions(query: request.query)
                try Task.checkCancellation()
                search.receive(response, for: request)
            case let .results(page):
                let response = try await SearchManager.shared.search(query: request.query, page: page)
                try Task.checkCancellation()
                if search.receive(response, for: request), page == 1 {
                    isSearchFieldFocused = false
                }
            }
        } catch {
            guard !Task.isCancelled, search.request == request else { return }
            DebugLogger.error("Search request failed", error: error)
            search.fail(error, for: request)
        }
    }
}

// MARK: - Previews

#Preview("Search View (Empty)") {
    SearchView(online: true, selectedTab: .constant(.search))
}

#Preview("Search View (Dark)") {
    SearchView(online: true, selectedTab: .constant(.search))
        .preferredColorScheme(.dark)
}
