//
//  DeepLinkManagerTests.swift
//  BookVaultTests
//
//  Phase 7b: APNs payload → DeepLink parsing (device-free).
//

import XCTest
@testable import BookVault

@MainActor
final class DeepLinkManagerTests: XCTestCase {
    // MARK: - Payload parsing

    func testParsesRestoreCompletePayload() {
        let bookId = "550e8400-e29b-41d4-a716-446655440000"
        let userInfo: [AnyHashable: Any] = [
            "aps": ["alert": ["title": "Audiobook Ready", "body": "…"], "sound": "default"],
            "bookId": bookId,
            "action": "restore_complete"
        ]

        let link = DeepLinkManager.deepLink(from: userInfo)

        XCTAssertEqual(link, .book(id: bookId))
    }

    func testMissingBookIdYieldsNil() {
        let userInfo: [AnyHashable: Any] = [
            "aps": ["alert": "Something"],
            "action": "restore_complete"
        ]
        XCTAssertNil(DeepLinkManager.deepLink(from: userInfo))
    }

    func testEmptyBookIdYieldsNil() {
        let userInfo: [AnyHashable: Any] = ["bookId": "", "action": "restore_complete"]
        XCTAssertNil(DeepLinkManager.deepLink(from: userInfo))
    }

    func testNonStringBookIdYieldsNil() {
        let userInfo: [AnyHashable: Any] = ["bookId": 12345, "action": "restore_complete"]
        XCTAssertNil(DeepLinkManager.deepLink(from: userInfo))
    }

    // MARK: - Published state

    func testHandleNotificationPublishesPendingLink() {
        let sut = DeepLinkManager()
        XCTAssertNil(sut.pendingDeepLink)

        sut.handleNotification(userInfo: ["bookId": "abc", "action": "restore_complete"])

        XCTAssertEqual(sut.pendingDeepLink, .book(id: "abc"))
    }

    func testHandleNotificationIgnoresUnrecognizedPayload() {
        let sut = DeepLinkManager()
        sut.handleNotification(userInfo: ["aps": ["alert": "hi"]])
        XCTAssertNil(sut.pendingDeepLink)
    }

    func testConsumeClearsPendingLink() {
        let sut = DeepLinkManager()
        sut.handleNotification(userInfo: ["bookId": "abc"])
        XCTAssertNotNil(sut.pendingDeepLink)

        sut.consume()

        XCTAssertNil(sut.pendingDeepLink)
    }

    // MARK: - In-app routing

    /// Used by the Now Playing sheet's title button, which can't use a
    /// NavigationLink because it is presented modally.
    func testOpenBookPublishesPendingLink() {
        let sut = DeepLinkManager()

        sut.openBook(id: "550e8400-e29b-41d4-a716-446655440000")

        XCTAssertEqual(sut.pendingDeepLink, .book(id: "550e8400-e29b-41d4-a716-446655440000"))
    }

    func testOpenBookIgnoresEmptyId() {
        let sut = DeepLinkManager()

        sut.openBook(id: "")

        XCTAssertNil(sut.pendingDeepLink)
    }

    /// Routing to a second book while one is pending must retarget, not be
    /// dropped — the player can be reopened for a different book.
    func testOpenBookReplacesPendingLink() {
        let sut = DeepLinkManager()
        sut.openBook(id: "first")

        sut.openBook(id: "second")

        XCTAssertEqual(sut.pendingDeepLink, .book(id: "second"))
    }
}

@MainActor
final class BookDetailResolutionTests: XCTestCase {
    let api = MockAPIClient()
    let cache = MockLibraryCacheManager()

    func testOfflineLookupUsesSyncedMetadataWithoutDownload() async throws {
        let first = TestFixtures.makeLibraryBook()
        let second = TestFixtures.makeLibraryBook(id: UUID(), title: "Second book")
        cache.cachedBooks = [first, second]
        let book = try await BookDetailLoader.resolve(id: second.id, online: false, api: api, cache: cache)
        XCTAssertEqual(book, second.asBook)
        XCTAssertTrue(api.fetchBookCalls.isEmpty)
    }

    func testOnlineLookupUsesFreshBook() async throws {
        let cached = TestFixtures.makeLibraryBook()
        cache.cachedBooks = [cached]
        var fresh = cached.asBook
        fresh.title = "Updated title"
        api.fetchBookResult = .success(fresh)
        let book = try await BookDetailLoader.resolve(id: fresh.id, online: true, api: api, cache: cache)
        XCTAssertEqual(book, fresh)
        XCTAssertEqual(cache.loadLibraryCalls, 0)
    }

    func testDisconnectDuringRequestFallsBackToCache() async throws {
        let cached = TestFixtures.makeLibraryBook()
        cache.cachedBooks = [cached]
        api.fetchBookResult = .failure(URLError(.networkConnectionLost))
        let book = try await BookDetailLoader.resolve(id: cached.id, online: true, api: api, cache: cache)
        XCTAssertEqual(book, cached.asBook)
    }

    func testMissingOfflineBookGivesUnavailableError() async {
        do {
            _ = try await BookDetailLoader.resolve(id: UUID(), online: false, api: api, cache: cache)
            XCTFail("Expected unavailable offline")
        } catch {
            XCTAssertEqual(error.localizedDescription, "This book’s details are unavailable offline.")
        }
        XCTAssertTrue(api.fetchBookCalls.isEmpty)
    }

    func testOnlineNotFoundDoesNotServeStaleMetadata() async {
        let cached = TestFixtures.makeLibraryBook()
        cache.cachedBooks = [cached]
        api.fetchBookResult = .failure(APIError.notFound)
        do {
            _ = try await BookDetailLoader.resolve(id: cached.id, online: true, api: api, cache: cache)
            XCTFail("Expected not found")
        } catch APIError.notFound {
            XCTAssertEqual(cache.loadLibraryCalls, 0)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
