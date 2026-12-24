import XCTest
@testable import BookVault

final class SearchSessionTests: XCTestCase {
    private func response(_ title: String, page: Int = 1, pages: Int = 1) -> SearchAll200Response {
        var book = Book.mockScreenshot
        book.title = title
        return SearchAll200Response(results: [book], pagination: .init(page: page, limit: 1, total: pages, pages: pages))
    }

    func testLateCompletionAndErrorCannotFinishSameQueryResubmission() throws {
        var search = SearchSession()
        search.edit("alpha")
        search.submit()
        let old = try XCTUnwrap(search.request)
        search.submit()
        let current = try XCTUnwrap(search.request)
        XCTAssertNotEqual(current, old)
        XCTAssertFalse(search.receive(response("Old"), for: old))
        search.fail(URLError(.timedOut), for: old)
        XCTAssertTrue(search.isLoadingResults)
        XCTAssertNil(search.errorMessage)
        XCTAssertTrue(search.receive(response("Current"), for: current))
        XCTAssertEqual(search.results?.results.first?.title, "Current")
    }

    func testOldPageCannotReplaceAnotherQueryOrRepopulateClearedSearch() throws {
        var search = SearchSession()
        search.edit("alpha")
        search.submit()
        search.receive(response("Alpha", pages: 2), for: try XCTUnwrap(search.request))
        search.loadNextPage()
        let page = try XCTUnwrap(search.request)
        search.edit("beta")
        search.submit()
        search.receive(response("Beta"), for: try XCTUnwrap(search.request))
        XCTAssertFalse(search.receive(response("Old page", page: 2, pages: 2), for: page))
        XCTAssertEqual(search.results?.results.map(\.title), ["Beta"])

        search.submit()
        let firstPage = try XCTUnwrap(search.request)
        search.edit("")
        XCTAssertFalse(search.receive(response("Beta"), for: firstPage))
        search.fail(URLError(.timedOut), for: firstPage)
        XCTAssertNil(search.results)
        XCTAssertNil(search.request)
        XCTAssertNil(search.errorMessage)
    }

    func testFailedPageRetriesSameNormalizedQueryAndPageExactlyOnce() throws {
        var search = SearchSession()
        search.edit("  alpha ")
        search.submit()
        search.receive(response("One", pages: 2), for: try XCTUnwrap(search.request))
        search.loadNextPage()
        let failed = try XCTUnwrap(search.request)
        XCTAssertEqual(failed.query, "alpha")
        XCTAssertEqual(failed.kind, .results(page: 2))
        search.loadNextPage()
        XCTAssertEqual(search.request, failed)
        search.fail(URLError(.timedOut), for: failed)
        XCTAssertNotNil(search.errorMessage)
        XCTAssertEqual(search.results?.results.map(\.title), ["One"])
        search.loadNextPage()
        let retry = try XCTUnwrap(search.request)
        XCTAssertNil(search.errorMessage)
        XCTAssertEqual(retry.kind, failed.kind)
        XCTAssertNotEqual(retry, failed)
        search.receive(response("Two", page: 2, pages: 2), for: retry)
        search.loadNextPage()
        XCTAssertNil(search.request)
        XCTAssertEqual(search.results?.results.map(\.title), ["One", "Two"])
    }

    func testSuggestionsCannotReturnAfterEditOrSubmission() throws {
        var search = SearchSession()
        search.edit("a")
        XCTAssertNil(search.request)
        search.edit("alpha")
        let old = try XCTUnwrap(search.request)
        search.edit("beta")
        search.edit("alpha")
        let current = try XCTUnwrap(search.request)
        let suggestions = GetSearchSuggestions200Response(books: [], authors: [], narrators: [])
        search.receive(suggestions, for: old)
        XCTAssertNil(search.suggestions)
        XCTAssertEqual(search.request, current)
        search.receive(suggestions, for: current)
        XCTAssertEqual(search.suggestions, suggestions)
        search.submit()
        search.receive(suggestions, for: current)
        XCTAssertNil(search.suggestions)
        XCTAssertTrue(search.isLoadingResults)
    }
}
