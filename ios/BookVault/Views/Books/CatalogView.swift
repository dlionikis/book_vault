//
//  CatalogView.swift
//  BookVault
//
//  Created by Claude Code on 12/26/25.
//  Renamed from BooksListView.swift on 12/29/25 (Phase 3: Library UX Alignment)
//

import SwiftUI

// MARK: - CatalogMode

enum CatalogMode: String {
    case books = "Books"
    case series = "Series"
}

// MARK: - CatalogView

struct CatalogView: View {
    @StateObject private var viewModel = CatalogViewModel()
    @ObservedObject private var authManager = AuthManager.shared

    private let columns = [
        GridItem(.adaptive(minimum: 150, maximum: 200), spacing: 16, alignment: .top)
    ]

    private var isLoading: Bool {
        viewModel.mode == .books ? viewModel.isLoading : viewModel.isLoadingSeriesView
    }

    private var isEmpty: Bool {
        viewModel.mode == .books ? viewModel.books.isEmpty : viewModel.seriesViewItems.isEmpty
    }

    private var errorMessage: String? {
        viewModel.mode == .books ? viewModel.errorMessage : viewModel.seriesViewErrorMessage
    }

    private var hasMorePages: Bool {
        viewModel.mode == .books ? viewModel.hasMorePages : viewModel.hasMoreSeriesViewPages
    }

    var body: some View {
        // swiftlint:disable:next redundant_discardable_let
        let _ = DebugLogger.info("🎨 CatalogView.body EVALUATED - isLoading: \(isLoading), booksCount: \(viewModel.books.count)")
        NavigationStack {
            ScrollView {
                if isLoading, isEmpty {
                    // Initial loading state
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading books...")
                            .foregroundStyle(PaletteColor.secondaryText)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 100)
                } else if let error = errorMessage {
                    // Error state
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 50))
                            .foregroundColor(.orange)
                        Text("Error Loading Books")
                            .font(.headline)
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(PaletteColor.secondaryText)
                            .multilineTextAlignment(.center)
                        Button("Try Again") {
                            Task {
                                await viewModel.loadCurrentMode()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                } else if isEmpty {
                    // Empty state
                    VStack(spacing: 16) {
                        Image(systemName: "books.vertical")
                            .font(.system(size: 50))
                            .foregroundStyle(PaletteColor.secondaryText)
                        Text("No Books Found")
                            .font(.headline)
                        Text("No books in catalog")
                            .font(.subheadline)
                            .foregroundStyle(PaletteColor.secondaryText)
                    }
                    .padding()
                } else {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("All Books")
                                .font(.title2)
                                .fontWeight(.bold)
                                .padding(.horizontal)

                            if viewModel.mode == .books {
                                LazyVGrid(columns: columns, spacing: 20) {
                                    ForEach(viewModel.books, id: \.id) { book in
                                        NavigationLink(destination: BookDetailView(book: book)) {
                                            BookGridItem(book: book)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier(A11y.bookCell(book.id.uuidString))
                                    }

                                    if viewModel.hasMorePages {
                                        ProgressView()
                                            .gridCellColumns(columns.count)
                                            .onAppear {
                                                Task {
                                                    await viewModel.loadMoreBooks()
                                                }
                                            }
                                    }
                                }
                                .padding(.horizontal)
                            } else {
                                LazyVGrid(columns: columns, spacing: 20) {
                                    ForEach(viewModel.seriesViewItems) { item in
                                        CatalogSeriesViewItemCell(item: item)
                                    }

                                    if viewModel.hasMoreSeriesViewPages {
                                        ProgressView()
                                            .gridCellColumns(columns.count)
                                            .onAppear {
                                                Task {
                                                    await viewModel.loadMoreSeriesView()
                                                }
                                            }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                    }
                    .padding(.vertical)
                }
            }
            .miniPlayerInset()
            .paletteScreen()
            .navigationTitle("Catalog")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Mode", selection: $viewModel.mode) {
                        Text(CatalogMode.books.rawValue).tag(CatalogMode.books)
                        Text(CatalogMode.series.rawValue).tag(CatalogMode.series)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                }
            }
            .refreshable {
                DebugLogger.info("🔄 CatalogView .refreshable TRIGGERED - isLoading: \(isLoading)")
                if Task.isCancelled {
                    DebugLogger.error("🔄 CatalogView .refreshable - Task ALREADY CANCELLED at start!")
                }
                await viewModel.refreshCurrentMode()
                DebugLogger.info("🔄 CatalogView .refreshable COMPLETED")
            }
        }
        .task {
            DebugLogger.info("🚀 CatalogView .task TRIGGERED")
            await viewModel.loadCurrentMode()
            DebugLogger.info("🚀 CatalogView .task COMPLETED")
        }
        .onChange(of: viewModel.mode) {
            Task {
                await viewModel.loadCurrentMode()
            }
        }
        .onDisappear {
            DebugLogger.info("👋 CatalogView onDisappear")
        }
    }
}

// MARK: - CatalogSeriesViewItemCell

/// Renders one row of the combined Series-mode feed: a series tile or a
/// standalone book tile, depending on which field is populated.
struct CatalogSeriesViewItemCell: View {
    let item: CatalogSeriesViewItem

    var body: some View {
        if let series = item.series {
            NavigationLink(destination: SeriesDetailView(seriesId: series.id.uuidString)) {
                SeriesGridItem(series: series)
            }
            .buttonStyle(.plain)
        } else if let book = item.book {
            NavigationLink(destination: BookDetailView(book: book)) {
                BookGridItem(book: book)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - BookGridItem

struct BookGridItem: View {
    let book: Book
    @State private var userProgress: UserProgress?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Cover image with progress overlay
            ZStack(alignment: .bottom) {
                CachedCoverImage(bookId: book.id, coverUrl: book.coverUrl)

                // Progress indicator
                if let progress = userProgress {
                    ProgressIndicator(progress: progress, runtimeMinutes: book.runtimeMinutes ?? 0)
                }
            }
            // Archive/restore badge (top-trailing); renders nothing when available.
            .overlay(alignment: .topTrailing) {
                ArchiveBadge(status: book.archiveStatus)
            }
            .frame(height: 200)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .shadow(radius: 4)

            // Book info
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(2)
                    .foregroundStyle(PaletteColor.primaryText)

                if let firstAuthor = book.authors.first {
                    Text(firstAuthor.name)
                        .font(.caption)
                        .foregroundStyle(PaletteColor.secondaryText)
                        .lineLimit(1)
                }

                // Runtime
                Text(formatRuntime(book.runtimeMinutes ?? 0))
                    .font(.caption2)
                    .foregroundStyle(PaletteColor.secondaryText)
            }
        }
        .task {
            // Fetch progress for this book
            await fetchProgress()
        }
    }

    private func fetchProgress() async {
        do {
            userProgress = try await ProgressManager.shared.fetchProgress(for: book.id.uuidString)
        } catch {
            // Silently fail - progress is optional
            DebugLogger.verbose("Failed to fetch progress for book \(book.id): \(error)")
        }
    }

    private func formatRuntime(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        if hours > 0 {
            return "\(hours)h \(mins)m"
        } else {
            return "\(mins)m"
        }
    }
}

// MARK: - CatalogCache

/// In-memory cache for catalog pages
private struct CatalogCache {
    var pages: [Int: [Book]] = [:]
    var totalPages: Int = 1
    var lastUpdate: Date?
    let ttl: TimeInterval = 600 // 10 minutes

    var isValid: Bool {
        guard let lastUpdate else { return false }
        return Date().timeIntervalSince(lastUpdate) < ttl
    }

    mutating func invalidate() {
        pages.removeAll()
        totalPages = 1
        lastUpdate = nil
    }
}

// MARK: - CatalogViewModel

@MainActor
class CatalogViewModel: ObservableObject {
    static let modeDefaultsKey = "catalogViewMode"

    @Published var books: [Book] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var hasMorePages = true

    /// Books/Series toggle state, persisted per-device (independent of Library's own toggle key).
    @Published var mode: CatalogMode = CatalogMode(
        rawValue: UserDefaults.standard.string(forKey: CatalogViewModel.modeDefaultsKey) ?? ""
    ) ?? .books {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: Self.modeDefaultsKey)
        }
    }

    @Published var seriesViewItems: [CatalogSeriesViewItem] = []
    @Published var isLoadingSeriesView = false
    @Published var seriesViewErrorMessage: String?
    @Published var hasMoreSeriesViewPages = true

    private let apiClient: any APIClientProtocol
    private var currentPage = 1
    private let pageSize = 20
    private var totalPages = 1
    private let instanceId = UUID().uuidString.prefix(8)

    private var seriesViewCurrentPage = 1
    private var seriesViewTotalPages = 1

    /// In-memory cache shared across all CatalogViewModel instances
    private static var cache = CatalogCache()

    init(apiClient: any APIClientProtocol = APIClient.shared) {
        self.apiClient = apiClient
        DebugLogger.info("🆕 CatalogViewModel INIT - instance: \(instanceId)")
    }

    /// Loads whichever mode (Books/Series) is currently active — call on
    /// first appearance and whenever `mode` changes.
    func loadCurrentMode() async {
        switch mode {
        case .books:
            await loadBooks()
        case .series:
            await loadSeriesView()
        }
    }

    /// Refreshes whichever mode (Books/Series) is currently active — for pull-to-refresh.
    func refreshCurrentMode() async {
        switch mode {
        case .books:
            await refreshBooks()
        case .series:
            await refreshSeriesView()
        }
    }

    func loadSeriesView() async {
        guard !isLoadingSeriesView else { return }
        guard seriesViewItems.isEmpty else { return } // already loaded this session

        isLoadingSeriesView = true
        seriesViewErrorMessage = nil
        seriesViewCurrentPage = 1

        do {
            let response = try await apiClient.fetchCatalogSeriesView(page: seriesViewCurrentPage, limit: pageSize)
            self.seriesViewItems = response.results
            self.seriesViewTotalPages = response.pagination.pages
            self.hasMoreSeriesViewPages = seriesViewCurrentPage < seriesViewTotalPages
            isLoadingSeriesView = false
        } catch {
            isLoadingSeriesView = false
            seriesViewErrorMessage = error.localizedDescription
        }
    }

    func loadMoreSeriesView() async {
        guard !isLoadingSeriesView, hasMoreSeriesViewPages else { return }

        let nextPage = seriesViewCurrentPage + 1
        isLoadingSeriesView = true
        seriesViewCurrentPage = nextPage

        do {
            let response = try await apiClient.fetchCatalogSeriesView(page: seriesViewCurrentPage, limit: pageSize)
            self.seriesViewItems.append(contentsOf: response.results)
            self.seriesViewTotalPages = response.pagination.pages
            self.hasMoreSeriesViewPages = seriesViewCurrentPage < seriesViewTotalPages
            isLoadingSeriesView = false
        } catch {
            isLoadingSeriesView = false
            seriesViewErrorMessage = error.localizedDescription
        }
    }

    func refreshSeriesView() async {
        do {
            let response = try await apiClient.fetchCatalogSeriesView(page: 1, limit: pageSize)
            self.seriesViewItems = response.results
            self.seriesViewTotalPages = response.pagination.pages
            self.seriesViewCurrentPage = 1
            self.hasMoreSeriesViewPages = seriesViewCurrentPage < seriesViewTotalPages
        } catch {
            let nsError = error as NSError
            if nsError.domain != NSURLErrorDomain || nsError.code != NSURLErrorCancelled {
                seriesViewErrorMessage = error.localizedDescription
            }
        }
    }

    deinit {
        DebugLogger.info("💀 CatalogViewModel DEINIT - instance: \(instanceId)")
    }

    func loadBooks() async {
        DebugLogger.info("📚 [\(instanceId)] loadBooks() START - isLoading: \(isLoading)")
        guard !isLoading else {
            DebugLogger.info("📚 loadBooks() SKIPPED - already loading")
            return
        }

        // Check cache first
        if Self.cache.isValid, !Self.cache.pages.isEmpty {
            DebugLogger.network("Using cached catalog (page 1)")
            self.books = Self.cache.pages.sorted { $0.key < $1.key }.flatMap(\.value)
            self.totalPages = Self.cache.totalPages
            self.currentPage = Self.cache.pages.keys.max() ?? 1
            self.hasMorePages = currentPage < totalPages
            DebugLogger.info("📚 loadBooks() END - used cache")
            return
        }

        DebugLogger.info("📚 [\(instanceId)] BEFORE setting isLoading=true, Task.isCancelled=\(Task.isCancelled)")
        isLoading = true
        DebugLogger.info("📚 [\(instanceId)] AFTER setting isLoading=true, Task.isCancelled=\(Task.isCancelled)")
        errorMessage = nil
        currentPage = 1

        DebugLogger.info("📚 [\(instanceId)] loadBooks() fetching from API...")

        // DEBUG: Test if the issue is with Task cancellation during ANY async work
        DebugLogger.info("📚 [\(instanceId)] DEBUG: sleeping 100ms to test cancellation...")
        do {
            try await Task.sleep(nanoseconds: 100_000_000) // 100ms
            DebugLogger.info("📚 [\(instanceId)] DEBUG: sleep completed successfully")
        } catch {
            DebugLogger.error("📚 [\(instanceId)] DEBUG: sleep was CANCELLED - \(error)")
        }

        do {
            let response = try await apiClient.fetchBooks(page: currentPage, limit: pageSize, sortBy: nil)
            DebugLogger.info("📚 loadBooks() API SUCCESS - got \(response.books.count) books")
            self.books = response.books
            self.totalPages = response.pagination.pages
            self.hasMorePages = currentPage < totalPages

            // Update cache
            Self.cache.pages = [1: response.books]
            Self.cache.totalPages = response.pagination.pages
            Self.cache.lastUpdate = Date()

            isLoading = false
            DebugLogger.info("📚 loadBooks() END - success")
        } catch {
            isLoading = false
            let isCancellation = (error as NSError).code == NSURLErrorCancelled
            DebugLogger.info("📚 loadBooks() FAILED - isCancellation: \(isCancellation), error: \(error)")
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreBooks() async {
        guard !isLoading, hasMorePages else { return }

        let nextPage = currentPage + 1

        // Check if next page is cached
        if Self.cache.isValid, let cachedPage = Self.cache.pages[nextPage] {
            DebugLogger.network("Using cached catalog (page \(nextPage))")
            self.books.append(contentsOf: cachedPage)
            self.currentPage = nextPage
            self.hasMorePages = currentPage < totalPages
            return
        }

        isLoading = true
        currentPage = nextPage

        do {
            let response = try await apiClient.fetchBooks(page: currentPage, limit: pageSize, sortBy: nil)
            self.books.append(contentsOf: response.books)
            self.totalPages = response.pagination.pages
            self.hasMorePages = currentPage < totalPages

            // Update cache
            Self.cache.pages[currentPage] = response.books
            Self.cache.totalPages = response.pagination.pages
            Self.cache.lastUpdate = Date()

            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func refreshBooks() async {
        // Pull-to-refresh: Don't set ANY @Published properties before the network call
        // because SwiftUI view re-evaluation during .refreshable can cancel the task.
        // See: SwiftUI .refreshable + @Published bug

        // Invalidate cache to force fresh data (this is not @Published, safe to call)
        Self.cache.invalidate()

        do {
            let response = try await apiClient.fetchBooks(page: 1, limit: pageSize, sortBy: nil)

            // Only update @Published properties AFTER the network call succeeds
            self.books = response.books
            self.totalPages = response.pagination.pages
            self.currentPage = 1
            self.hasMorePages = currentPage < totalPages

            // Update cache
            Self.cache.pages = [1: response.books]
            Self.cache.totalPages = response.pagination.pages
            Self.cache.lastUpdate = Date()
        } catch {
            // Only show error if it wasn't a cancellation (user swiped away, etc.)
            let nsError = error as NSError
            if nsError.domain != NSURLErrorDomain || nsError.code != NSURLErrorCancelled {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - ProgressBar

struct ProgressBar: View {
    @Environment(\.bookPalette) private var palette
    let progress: UserProgress
    let runtimeMinutes: Int

    private var progressPercentage: Double {
        let totalSeconds = Double(runtimeMinutes * 60)
        guard totalSeconds > 0 else { return 0 }
        return min(progress.positionSeconds / totalSeconds, 1.0)
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                Rectangle()
                    .fill(Color.black.opacity(0.85))

                // Progress
                Rectangle()
                    .fill(palette.artworkProgress)
                    .frame(width: geometry.size.width * progressPercentage)
            }
        }
        .frame(height: 6)
    }
}

// MARK: - ProgressIndicator

struct ProgressIndicator: View {
    @Environment(\.bookPalette) private var palette
    let progress: UserProgress
    let runtimeMinutes: Int

    private var progressPercentage: Double {
        let totalSeconds = Double(runtimeMinutes * 60)
        guard totalSeconds > 0 else { return 0 }
        return min(progress.positionSeconds / totalSeconds, 1.0)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background
                    Rectangle()
                        .fill(Color.black.opacity(0.85))

                    // Progress
                    Rectangle()
                        .fill(palette.artworkProgress)
                        .frame(width: geometry.size.width * progressPercentage)
                }
            }
            .frame(height: 4)

            // Completed badge
            if progress.completed {
                HStack {
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                        Text("Completed")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green)
                }
            }
        }
    }
}

// MARK: - Previews

#Preview("Empty State") {
    CatalogView()
}

#Preview("Grid Item - Standard") {
    NavigationStack {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 200))], spacing: 20) {
                NavigationLink(destination: BookDetailView(book: .mockStandard)) {
                    BookGridItem(book: .mockStandard)
                }
                NavigationLink(destination: BookDetailView(book: .mockLongTitle)) {
                    BookGridItem(book: .mockLongTitle)
                }
                NavigationLink(destination: BookDetailView(book: .mockMultipleAuthors)) {
                    BookGridItem(book: .mockMultipleAuthors)
                }
                NavigationLink(destination: BookDetailView(book: .mockMinimal)) {
                    BookGridItem(book: .mockMinimal)
                }
            }
            .padding()
        }
        .paletteScreen()
        .navigationTitle("Catalog")
    }
}

#Preview("Dark Mode") {
    NavigationStack {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 200))], spacing: 20) {
                NavigationLink(destination: BookDetailView(book: .mockStandard)) {
                    BookGridItem(book: .mockStandard)
                }
                NavigationLink(destination: BookDetailView(book: .mockLongTitle)) {
                    BookGridItem(book: .mockLongTitle)
                }
            }
            .padding()
        }
        .paletteScreen()
        .navigationTitle("Catalog")
    }
    .preferredColorScheme(.dark)
}
