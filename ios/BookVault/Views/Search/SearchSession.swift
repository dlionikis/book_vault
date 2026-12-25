import Foundation

/// Search screen state. Each submission has its own identity, including retries
/// of the same query, so an earlier completion cannot finish a newer request.
struct SearchSession {
    struct Request: Equatable {
        enum Kind: Equatable {
            case suggestions
            case results(page: Int)
        }

        let id = UUID()
        let query: String
        let kind: Kind
    }

    private(set) var text = ""
    private(set) var request: Request?
    private(set) var suggestions: GetSearchSuggestions200Response?
    private(set) var results: SearchAll200Response?
    private(set) var errorMessage: String?

    private var query: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isLoadingResults: Bool {
        if case .results = request?.kind { return true }
        return false
    }

    mutating func edit(_ value: String) {
        guard value != text else { return }
        text = value
        results = nil
        suggestions = nil
        errorMessage = nil
        request = query.count >= 2 ? Request(query: query, kind: .suggestions) : nil
    }

    mutating func submit() {
        guard query.count >= 2 else { return }
        suggestions = nil
        results = nil
        errorMessage = nil
        request = Request(query: query, kind: .results(page: 1))
    }

    mutating func loadNextPage() {
        guard request == nil, let page = results?.pagination, page.page < page.pages else { return }
        errorMessage = nil
        request = Request(query: query, kind: .results(page: page.page + 1))
    }

    mutating func receive(_ response: GetSearchSuggestions200Response, for completed: Request) {
        guard request == completed, completed.kind == .suggestions else { return }
        suggestions = response
        request = nil
    }

    @discardableResult
    mutating func receive(_ response: SearchAll200Response, for completed: Request) -> Bool {
        guard request == completed, case let .results(page) = completed.kind else { return false }
        if page == 1 {
            results = response
        } else {
            results?.results.append(contentsOf: response.results)
            results?.pagination = response.pagination
        }
        request = nil
        return true
    }

    mutating func fail(_ error: Error, for completed: Request) {
        guard request == completed else { return }
        if case .results = completed.kind {
            errorMessage = error.localizedDescription
        }
        request = nil
    }
}
