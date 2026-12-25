// Run against ios/scripts/fixtures/search-race.py using the command in the iOS review plan.
import XCTest

@MainActor
final class SearchResponseOrderUITests: XCTestCase {
    private let app = XCUIApplication()
    private let base = URL(string: "http://127.0.0.1:48716")!

    override func setUp() async throws {
        try await super.setUp()
        try XCTSkipUnless(ProcessInfo.processInfo.environment["BOOKVAULT_SEARCH_FIXTURE"] == "1",
                          "Requires the loopback search fixture and matching Debug API_BASE_URL")
        continueAfterFailure = false
        await MainActor.run {
            app.launchArguments = ["--uitesting", "--harness-library"]
            app.launch()
            let tab = app.tabBars.buttons["Catalog"]
            XCTAssertTrue(tab.waitForExistence(timeout: 10))
            tab.tap()
            app.buttons["Search catalog"].tap()
        }
    }

    func testDelayedFullSearch() async throws {
        try await verifyReplacement(of: "older", staleTitle: "Older result 1")
    }

    func testDelayedPagination() async throws {
        try await verifyReplacement(of: "paged", staleTitle: "Paged result 2")
    }

    func testClearingWhileSearchIsPending() async throws {
        submit("clear")
        try await waitUntilHeld("clear")
        app.buttons["Clear search"].tap()
        try await release("clear")
        XCTAssertFalse(result("Clear result 1").waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Search Your Library"].exists)
    }

    func testSuggestionsGiveWayToSubmittedResults() {
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText("alpha")
        let suggestion = result("Alpha suggestion")
        XCTAssertTrue(suggestion.waitForExistence(timeout: 6))
        field.typeText("\n")
        XCTAssertTrue(result("Alpha result 1").waitForExistence(timeout: 6))
        XCTAssertFalse(suggestion.exists)
    }

    func testFailedPageCanBeRetried() {
        submit("retry")
        let retry = app.buttons["Retry loading more results"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10))
        XCTAssertTrue(result("Retry result 1").exists)
        retry.tap()
        XCTAssertTrue(result("Retry result 2").waitForExistence(timeout: 8))
        XCTAssertTrue(result("Retry result 1").exists)
        XCTAssertFalse(retry.exists)
    }

    private var field: XCUIElement { app.textFields["Search audiobooks"] }

    private func submit(_ query: String) {
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText(query + "\n")
    }

    private func result(_ title: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    private func waitUntilHeld(_ query: String) async throws {
        for _ in 0 ..< 80 {
            let (data, _) = try await URLSession.shared.data(from: base.appendingPathComponent("pending/" + query))
            if try JSONDecoder().decode([String: Bool].self, from: data)["pending"] == true { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTFail("Fixture never received the request for " + query)
    }

    private func release(_ query: String) async throws {
        var request = URLRequest(url: base.appendingPathComponent("release/" + query))
        request.httpMethod = "POST"
        let (_, response) = try await URLSession.shared.data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
    }

    private func verifyReplacement(of older: String, staleTitle: String) async throws {
        submit(older)
        try await waitUntilHeld(older)
        app.buttons["Clear search"].tap()
        submit("newer")
        XCTAssertTrue(result("Newer result 1").waitForExistence(timeout: 8))
        try await release(older)
        XCTAssertFalse(result(staleTitle).waitForExistence(timeout: 2))
        XCTAssertTrue(result("Newer result 1").exists)
        XCTAssertEqual(field.value as? String, "newer")
    }
}
