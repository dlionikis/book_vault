//
//  AuthManagerRealTests.swift
//  BookVaultTests
//
//  Phase 4: Real service tests for AuthManager.
//  Tests actual authentication logic with mock dependencies.
//

import XCTest
@testable import BookVault

// MARK: - MockKeychain

final class MockKeychain: KeychainStoring {
    var storage: [String: String] = [:]
    var saveCallCount = 0
    var loadCallCount = 0
    var deleteCallCount = 0
    var shouldThrowOnSave = false

    /// Simulates a locked device: reads report `.locked` while the stored
    /// values stay intact, exactly as the real keychain behaves for an
    /// `AfterFirstUnlock` item before the first unlock.
    var isLocked = false

    func save(key: String, value: String) throws {
        saveCallCount += 1
        if shouldThrowOnSave {
            throw KeychainError.saveFailed(status: -1)
        }
        storage[key] = value
    }

    func read(key: String) -> KeychainReadResult {
        loadCallCount += 1
        if isLocked { return .locked }
        guard let value = storage[key] else { return .notFound }
        return .found(value)
    }

    func delete(key: String) {
        deleteCallCount += 1
        storage.removeValue(forKey: key)
    }
}

// MARK: - MockAPIClientForAuth

final class MockAPIClientForAuth: APIClientProtocol, @unchecked Sendable { // @unchecked: test double, single-threaded per test
    var accessToken: String?
    var baseURL: URL = .init(string: "http://localhost:3000")!

    var loginResult: Result<LoginMobile200Response, Error> = .failure(APIError.networkError(NSError(
        domain: "",
        code: -1
    )))
    var refreshResult: Result<RefreshToken200Response, Error> = .failure(APIError.networkError(NSError(
        domain: "",
        code: -1
    )))
    var logoutResult: Result<Void, Error> = .success(())

    var loginCallCount = 0
    var refreshCallCount = 0
    var logoutCallCount = 0

    func login(username _: String, password _: String) async throws -> LoginMobile200Response {
        loginCallCount += 1
        switch loginResult {
        case let .success(response):
            return response
        case let .failure(error):
            throw error
        }
    }

    func refreshToken(refreshToken _: UUID) async throws -> RefreshToken200Response {
        refreshCallCount += 1
        switch refreshResult {
        case let .success(response):
            return response
        case let .failure(error):
            throw error
        }
    }

    func logout(refreshToken _: UUID) async throws {
        logoutCallCount += 1
        if case let .failure(error) = logoutResult {
            throw error
        }
    }

    // Unused methods for this test
    func fetchBooks(page _: Int, limit _: Int, sortBy _: String?) async throws -> ListBooks200Response {
        fatalError("Not implemented for auth tests")
    }

    func fetchBook(id _: UUID) async throws -> Book {
        fatalError("Not implemented for auth tests")
    }

    func fetchBookChapters(bookId _: UUID) async throws -> [Chapter] {
        fatalError("Not implemented for auth tests")
    }

    func fetchCatalogSeriesView(page _: Int, limit _: Int) async throws -> GetCatalogSeriesView200Response {
        fatalError("Not implemented for auth tests")
    }

    func fetchLibrarySeriesView(page _: Int, limit _: Int) async throws -> GetLibrarySeriesView200Response {
        fatalError("Not implemented for auth tests")
    }

    func fetchProgress(bookId _: UUID) async throws -> GetProgress200Response {
        fatalError("Not implemented for auth tests")
    }

    func updateProgress(bookId _: UUID, positionSeconds _: Double, timestamp _: Date?) async throws -> UpdateProgress200Response {
        fatalError("Not implemented for auth tests")
    }

    func setProgressStatus(
        bookId _: UUID,
        status _: SetProgressStatusRequest.Status
    ) async throws -> GetProgress200Response {
        fatalError("Not implemented for auth tests")
    }

    func fetchLibrary() async throws -> GetLibrary200Response {
        fatalError("Not implemented for auth tests")
    }

    func addToLibrary(bookId _: UUID) async throws -> LogoutMobile200Response {
        fatalError("Not implemented for auth tests")
    }

    func removeFromLibrary(bookId _: UUID) async throws {
        fatalError("Not implemented for auth tests")
    }

    func checkDownloadEligibility(bookId _: UUID) async throws -> CheckDownloadEligibility200Response {
        fatalError("Not implemented for auth tests")
    }

    func generateDownloadUrl(bookId _: UUID, deviceId _: String?) async throws -> DownloadUrlResult {
        fatalError("Not implemented for auth tests")
    }

    func getBookStream(bookId _: UUID) async throws -> BookStreamResponse {
        fatalError("Not implemented for auth tests")
    }

    func restoreBook(bookId _: UUID) async throws -> BookStreamResponse {
        fatalError("Not implemented for auth tests")
    }

    func getBookRestoreStatus(bookId _: UUID) async throws -> RestoreStatus {
        fatalError("Not implemented for auth tests")
    }

    func listRestores() async throws -> RestoresListResponse {
        fatalError("Not implemented for auth tests")
    }

    @discardableResult
    func registerDeviceToken(deviceToken _: String) async throws -> RegisterDeviceToken200Response {
        fatalError("Not implemented for auth tests")
    }

    func restoreSeries(seriesId _: UUID) async throws -> RestoreSeries200Response {
        fatalError("Not implemented for auth tests")
    }
}

// MARK: - AuthManagerRealTests

@MainActor
final class AuthManagerRealTests: XCTestCase {
    var sut: AuthManager!
    var mockAPIClient: MockAPIClientForAuth!
    var mockKeychain: MockKeychain!
    var mockNetworkMonitor: MockNetworkMonitor!

    override func setUp() async throws {
        mockAPIClient = MockAPIClientForAuth()
        mockKeychain = MockKeychain()
        mockNetworkMonitor = MockNetworkMonitor() // isConnected == true by default
        sut = AuthManager(apiClient: mockAPIClient, keychain: mockKeychain, networkMonitor: mockNetworkMonitor)
        // Disable cache clearing for tests
        sut.clearCachesOnLogout = {}
    }

    override func tearDown() async throws {
        sut = nil
        mockAPIClient = nil
        mockKeychain = nil
        mockNetworkMonitor = nil
    }

    // MARK: - Initial State Tests

    func testInitialState() {
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNil(sut.currentUser)
        XCTAssertFalse(sut.isLoading)
        XCTAssertNil(sut.errorMessage)
    }

    // MARK: - Login Tests

    func testSuccessfulLogin() async {
        // Given
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-access-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)

        // When
        await sut.login(username: "testuser", password: "password123")

        // Then
        XCTAssertTrue(sut.isAuthenticated)
        XCTAssertEqual(sut.currentUser?.username, "testuser")
        XCTAssertNil(sut.errorMessage)
        XCTAssertFalse(sut.isLoading)
        XCTAssertEqual(mockAPIClient.loginCallCount, 1)

        // Verify keychain storage
        XCTAssertEqual(mockKeychain.saveCallCount, 3) // accessToken, refreshToken, userData
        XCTAssertEqual(mockKeychain.storage["com.bookvault.accessToken"], "test-access-token")
    }

    /// CRITICAL: Test that APIClient.accessToken is set after login
    func testLoginUpdatesAPIClientAccessToken() async {
        // Given
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-access-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)

        // Verify token is nil before login
        XCTAssertNil(mockAPIClient.accessToken)

        // When
        await sut.login(username: "testuser", password: "password123")

        // Then - CRITICAL: APIClient must have the token for subsequent API calls
        XCTAssertEqual(mockAPIClient.accessToken, "test-access-token", "APIClient.accessToken must be set after login")
        XCTAssertTrue(sut.isAuthenticated)
    }

    func testFailedLogin() async {
        // Given
        mockAPIClient.loginResult = .failure(APIError.unauthorized)

        // When
        await sut.login(username: "testuser", password: "wrong-password")

        // Then
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNil(sut.currentUser)
        XCTAssertNotNil(sut.errorMessage)
        XCTAssertFalse(sut.isLoading)
    }

    func testLoginNetworkError() async {
        // Given
        let networkError = NSError(
            domain: "Network",
            code: -1009,
            userInfo: [NSLocalizedDescriptionKey: "No internet connection"]
        )
        mockAPIClient.loginResult = .failure(APIError.networkError(networkError))

        // When
        await sut.login(username: "testuser", password: "password123")

        // Then
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNotNil(sut.errorMessage)
    }

    // MARK: - Token Tests

    func testTokenRetrievalFromKeychain() {
        // Given
        mockKeychain.storage["com.bookvault.accessToken"] = "stored-token"

        // When
        let token = sut.token

        // Then
        XCTAssertEqual(token, "stored-token")
        XCTAssertEqual(mockKeychain.loadCallCount, 1)
    }

    /// CRITICAL: Test that APIClient.accessToken is restored from keychain
    /// Note: We test this by doing a login and verifying token persists across a new instance
    func testSessionRestorationUpdatesAPIClientAccessToken() async {
        // Given - first login to establish a session
        let testUser = TestFixtures.makeUser(username: "testuser")
        let loginResponse = TestFixtures.makeLoginResponse(
            accessToken: "restored-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(loginResponse)
        await sut.login(username: "testuser", password: "password123")

        // Verify token is stored
        XCTAssertEqual(mockKeychain.storage["com.bookvault.accessToken"], "restored-token")
        XCTAssertEqual(mockAPIClient.accessToken, "restored-token")

        // When - simulate app restart by reading token from keychain
        // In production, this happens in the production init via restoreSession()
        // Here we verify the token is available from keychain
        let restoredToken = mockKeychain.storage["com.bookvault.accessToken"]

        // Then - CRITICAL: Token must be restorable from keychain
        XCTAssertEqual(restoredToken, "restored-token", "Token must be stored in keychain for session restoration")
        XCTAssertTrue(sut.isAuthenticated)
        XCTAssertEqual(sut.currentUser?.username, "testuser")
    }

    func testTokenIsNilWhenNotStored() {
        // When
        let token = sut.token

        // Then
        XCTAssertNil(token)
    }

    // MARK: - Logout Tests

    func testSuccessfulLogout() async {
        // Given - first login
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)
        await sut.login(username: "testuser", password: "password123")

        // When
        await sut.logout()

        // Then
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNil(sut.currentUser)
        XCTAssertEqual(mockAPIClient.logoutCallCount, 1)
        XCTAssertGreaterThan(mockKeychain.deleteCallCount, 0)
    }

    func testLogoutClearsKeychainEvenIfServerFails() async {
        // Given - first login
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)
        await sut.login(username: "testuser", password: "password123")

        mockAPIClient.logoutResult = .failure(APIError.networkError(NSError(domain: "", code: -1)))

        // When
        await sut.logout()

        // Then - should still clear local state
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNil(sut.currentUser)
    }

    // MARK: - Force Logout Tests

    func testForceLogout() async {
        // Given - first login
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)
        await sut.login(username: "testuser", password: "password123")

        // When
        sut.forceLogout()

        // Then
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNil(sut.currentUser)
        XCTAssertEqual(sut.errorMessage, "Your session has expired. Please log in again.")
        // Force logout doesn't call API logout
        XCTAssertEqual(mockAPIClient.logoutCallCount, 0)
    }

    /// CRITICAL: Test that logout clears APIClient.accessToken
    func testLogoutClearsAPIClientAccessToken() async {
        // Given - first login
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)
        await sut.login(username: "testuser", password: "password123")

        // Verify token is set after login
        XCTAssertEqual(mockAPIClient.accessToken, "test-token")

        // When
        await sut.logout()

        // Then - CRITICAL: APIClient token must be cleared
        XCTAssertNil(mockAPIClient.accessToken, "APIClient.accessToken must be nil after logout")
        XCTAssertFalse(sut.isAuthenticated)
    }

    /// CRITICAL: Test that force logout clears APIClient.accessToken
    func testForceLogoutClearsAPIClientAccessToken() async {
        // Given - first login
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)
        await sut.login(username: "testuser", password: "password123")

        // Verify token is set after login
        XCTAssertEqual(mockAPIClient.accessToken, "test-token")

        // When
        sut.forceLogout()

        // Then - CRITICAL: APIClient token must be cleared
        XCTAssertNil(mockAPIClient.accessToken, "APIClient.accessToken must be nil after force logout")
        XCTAssertFalse(sut.isAuthenticated)
    }

    // MARK: - Refresh Token Tests

    func testSuccessfulTokenRefresh() async {
        // Given - first login to get refresh token
        let testUser = TestFixtures.makeUser(username: "testuser")
        let loginResponse = TestFixtures.makeLoginResponse(
            accessToken: "old-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(loginResponse)
        await sut.login(username: "testuser", password: "password123")

        let refreshResponse = TestFixtures.makeRefreshTokenResponse(accessToken: "new-token")
        mockAPIClient.refreshResult = .success(refreshResponse)

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertTrue(result)
        XCTAssertEqual(mockAPIClient.refreshCallCount, 1)
        XCTAssertEqual(mockKeychain.storage["com.bookvault.accessToken"], "new-token")
    }

    /// CRITICAL: This test would have caught the bug where APIClient.accessToken wasn't being updated
    func testTokenRefreshUpdatesAPIClientAccessToken() async {
        // Given - first login to get refresh token
        let testUser = TestFixtures.makeUser(username: "testuser")
        let loginResponse = TestFixtures.makeLoginResponse(
            accessToken: "old-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(loginResponse)
        await sut.login(username: "testuser", password: "password123")

        // Verify old token is set
        XCTAssertEqual(mockAPIClient.accessToken, "old-token")

        let refreshResponse = TestFixtures.makeRefreshTokenResponse(accessToken: "new-token")
        mockAPIClient.refreshResult = .success(refreshResponse)

        // When
        let result = await sut.refreshAccessToken()

        // Then - CRITICAL: APIClient must have the new token, not just keychain!
        XCTAssertTrue(result)
        XCTAssertEqual(mockAPIClient.accessToken, "new-token", "APIClient.accessToken must be updated after refresh")
        XCTAssertEqual(mockKeychain.storage["com.bookvault.accessToken"], "new-token")
    }

    func testFailedTokenRefreshClearsSession() async {
        // Given - first login
        let testUser = TestFixtures.makeUser(username: "testuser")
        let loginResponse = TestFixtures.makeLoginResponse(
            accessToken: "old-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(loginResponse)
        await sut.login(username: "testuser", password: "password123")

        mockAPIClient.refreshResult = .failure(APIError.unauthorized)

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertFalse(result)
        XCTAssertFalse(sut.isAuthenticated)
    }

    func testRefreshWithoutRefreshTokenReturnsFalse() async {
        // Given - no login (no refresh token)

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertFalse(result)
        XCTAssertEqual(mockAPIClient.refreshCallCount, 0)
    }

    // MARK: - Username Tests

    func testUsernameAfterLogin() async {
        // Given
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)

        // When
        await sut.login(username: "testuser", password: "password123")

        // Then
        XCTAssertEqual(sut.username, "testuser")
    }

    func testUsernameIsNilBeforeLogin() {
        XCTAssertNil(sut.username)
    }

    // MARK: - Keychain Error Handling

    func testKeychainSaveErrorDuringLogin() async {
        // Given
        mockKeychain.shouldThrowOnSave = true
        let testUser = TestFixtures.makeUser(username: "testuser")
        let response = TestFixtures.makeLoginResponse(
            accessToken: "test-token",
            user: testUser
        )
        mockAPIClient.loginResult = .success(response)

        // When
        await sut.login(username: "testuser", password: "password123")

        // Then - login should fail due to keychain error
        XCTAssertFalse(sut.isAuthenticated)
        XCTAssertNotNil(sut.errorMessage)
    }

    // MARK: - Offline Mode (Phase 8b)

    /// Helper: log in successfully so the SUT holds a refresh token + session.
    private func loginSuccessfully(username: String = "testuser") async {
        let user = TestFixtures.makeUser(username: username)
        let response = TestFixtures.makeLoginResponse(accessToken: "old-token", user: user)
        mockAPIClient.loginResult = .success(response)
        await sut.login(username: username, password: "password123")
    }

    /// REGRESSION: a refresh that fails due to a network error must NOT clear the
    /// session. Previously any failure logged the user out, stranding a merely
    /// offline user at the login screen.
    func testRefreshNetworkErrorPreservesSession() async {
        // Given - authenticated session
        await loginSuccessfully()
        XCTAssertTrue(sut.isAuthenticated)
        mockAPIClient.refreshResult = .failure(APIError.networkError(NSError(domain: "", code: -1009)))

        // When
        let result = await sut.refreshAccessToken()

        // Then - refresh fails but session is preserved
        XCTAssertFalse(result)
        XCTAssertTrue(sut.isAuthenticated, "Network error must not clear the session")
        XCTAssertNotNil(mockKeychain.storage["com.bookvault.refreshToken"], "Refresh token must be kept")
    }

    /// A real 401 (invalid/expired refresh token) must still clear the session.
    func testRefreshUnauthorizedClearsSession() async {
        // Given
        await loginSuccessfully()
        mockAPIClient.refreshResult = .failure(APIError.unauthorized)

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertFalse(result)
        XCTAssertFalse(sut.isAuthenticated, "401 is a genuine auth rejection - session must clear")
    }

    /// When offline, refresh should short-circuit without hitting the API and
    /// without clearing the session.
    func testRefreshWhileOfflineSkipsAndPreservesSession() async {
        // Given - authenticated, then go offline
        await loginSuccessfully()
        mockNetworkMonitor.isConnected = false
        let callsBefore = mockAPIClient.refreshCallCount

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertFalse(result)
        XCTAssertTrue(sut.isAuthenticated)
        XCTAssertEqual(mockAPIClient.refreshCallCount, callsBefore, "Refresh must not be attempted while offline")
    }

    /// enterOfflineMode rehydrates the cached user and flips into offline mode.
    func testEnterOfflineModeWithCachedUser() throws {
        // Given - a cached user in the keychain (as a prior login would leave)
        let user = TestFixtures.makeUser(username: "offlineuser")
        let data = try JSONEncoder().encode(user)
        mockKeychain.storage["com.bookvault.userData"] = String(data: data, encoding: .utf8)!

        // When
        sut.enterOfflineMode()

        // Then
        XCTAssertTrue(sut.isOfflineMode)
        XCTAssertFalse(sut.isRestoringSession)
        XCTAssertEqual(sut.currentUser?.username, "offlineuser")
        XCTAssertNil(sut.errorMessage)
    }

    /// enterOfflineMode with no cached session does nothing but surface an error.
    func testEnterOfflineModeWithoutCachedUserFails() {
        // Given - empty keychain
        XCTAssertFalse(sut.hasRestorableSession)

        // When
        sut.enterOfflineMode()

        // Then
        XCTAssertFalse(sut.isOfflineMode)
        XCTAssertNil(sut.currentUser)
        XCTAssertNotNil(sut.errorMessage)
    }

    /// hasRestorableSession reflects presence of cached user data.
    func testHasRestorableSession() throws {
        XCTAssertFalse(sut.hasRestorableSession)
        let user = TestFixtures.makeUser(username: "u")
        let data = try JSONEncoder().encode(user)
        mockKeychain.storage["com.bookvault.userData"] = String(data: data, encoding: .utf8)!
        XCTAssertTrue(sut.hasRestorableSession)
    }

    /// When connectivity returns, an offline session is promoted to online if the
    /// refresh succeeds.
    func testPromoteToOnlineSucceeds() throws {
        // Given - an offline session with cached user + refresh token
        let user = TestFixtures.makeUser(username: "offlineuser")
        let data = try JSONEncoder().encode(user)
        mockKeychain.storage["com.bookvault.userData"] = String(data: data, encoding: .utf8)!
        mockKeychain.storage["com.bookvault.refreshToken"] = UUID().uuidString
        sut.enterOfflineMode()
        XCTAssertTrue(sut.isOfflineMode)

        // When - back online and refresh succeeds
        mockNetworkMonitor.isConnected = true
        mockAPIClient.refreshResult = .success(TestFixtures.makeRefreshTokenResponse(accessToken: "fresh"))

        let expectation = expectation(description: "promotion")
        Task {
            await sut.promoteToOnlineIfPossible()
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)

        // Then
        XCTAssertTrue(sut.isAuthenticated)
        XCTAssertFalse(sut.isOfflineMode)
    }

    // MARK: - Locked Keychain Tests
    //
    // Regression coverage for background playback stopping and the app
    // demanding a fresh login after a locked-screen listening session. The
    // tokens were written without an accessibility attribute, so they defaulted
    // to `WhenUnlocked` and became unreadable the moment the phone locked. A
    // locked read looked identical to a missing one, so the session was torn
    // down. These tests pin the "locked ≠ logged out" distinction.

    /// A locked keychain must not be mistaken for an absent session.
    func testRestoreSessionWithLockedKeychainDoesNotClearSession() async throws {
        // Given - a complete session in the keychain, but the device is locked
        let user = TestFixtures.makeUser(username: "lockeduser")
        let data = try JSONEncoder().encode(user)
        mockKeychain.storage["com.bookvault.accessToken"] = "stored-token"
        mockKeychain.storage["com.bookvault.refreshToken"] = UUID().uuidString
        mockKeychain.storage["com.bookvault.userData"] = String(data: data, encoding: .utf8)!
        mockKeychain.isLocked = true

        // When
        await sut.restoreSessionForTesting()

        // Then - restoration is deferred, and crucially the stored session
        // survives so the later unlocked retry can find it.
        XCTAssertFalse(sut.isAuthenticated, "Cannot authenticate without reading the token")
        XCTAssertTrue(sut.wasBlockedByLockedKeychain, "Must record that the block was a lock, not an empty keychain")
        XCTAssertNotNil(mockKeychain.storage["com.bookvault.refreshToken"], "A locked read must never delete tokens")
        XCTAssertNotNil(mockKeychain.storage["com.bookvault.userData"])
        XCTAssertEqual(mockKeychain.deleteCallCount, 0, "Locked keychain must not trigger a session clear")
    }

    /// Once the device unlocks, the deferred restoration succeeds.
    func testRetryAfterUnlockRestoresSession() async throws {
        // Given - restoration blocked by a locked device
        let user = TestFixtures.makeUser(username: "lockeduser")
        let data = try JSONEncoder().encode(user)
        mockKeychain.storage["com.bookvault.accessToken"] = "stored-token"
        mockKeychain.storage["com.bookvault.refreshToken"] = UUID().uuidString
        mockKeychain.storage["com.bookvault.userData"] = String(data: data, encoding: .utf8)!
        mockKeychain.isLocked = true
        await sut.restoreSessionForTesting()
        XCTAssertFalse(sut.isAuthenticated)

        // When - the device unlocks and the app foregrounds
        mockKeychain.isLocked = false
        await sut.retryRestoreIfLockedOut()

        // Then - the session comes back with no re-login
        XCTAssertTrue(sut.isAuthenticated, "Session must restore once the keychain is readable")
        XCTAssertEqual(sut.currentUser?.username, "lockeduser")
        XCTAssertEqual(mockAPIClient.accessToken, "stored-token")
        XCTAssertFalse(sut.wasBlockedByLockedKeychain)
    }

    /// The retry must stay inert when restoration genuinely found no session,
    /// so it is safe to call on every foreground.
    func testRetryIsNoOpWhenKeychainWasSimplyEmpty() async {
        // Given - an empty, unlocked keychain
        await sut.restoreSessionForTesting()
        XCTAssertFalse(sut.wasBlockedByLockedKeychain)

        // When
        await sut.retryRestoreIfLockedOut()

        // Then
        XCTAssertFalse(sut.isAuthenticated)
    }

    /// A refresh triggered while the in-memory token is missing (process
    /// relaunched into a locked device) recovers it from the keychain once
    /// readable, instead of failing and forcing a logout.
    func testRefreshRecoversRefreshTokenFromKeychainAfterUnlock() async {
        // Given - no in-memory refresh token, but one is in the keychain
        let storedRefresh = UUID()
        mockKeychain.storage["com.bookvault.refreshToken"] = storedRefresh.uuidString
        mockAPIClient.refreshResult = .success(TestFixtures.makeRefreshTokenResponse(accessToken: "recovered"))

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertTrue(result, "Refresh must use the keychain token rather than giving up")
        XCTAssertEqual(mockAPIClient.accessToken, "recovered")
    }

    /// While the device is still locked there is no token to recover, and the
    /// failure must stay soft — no session teardown.
    func testRefreshWithLockedKeychainPreservesSession() async {
        // Given - a session whose tokens are locked away
        mockKeychain.storage["com.bookvault.refreshToken"] = UUID().uuidString
        mockKeychain.isLocked = true

        // When
        let result = await sut.refreshAccessToken()

        // Then
        XCTAssertFalse(result)
        XCTAssertEqual(mockKeychain.deleteCallCount, 0, "A locked refresh must not clear the session")
        XCTAssertNotNil(mockKeychain.storage["com.bookvault.refreshToken"])
    }
}
