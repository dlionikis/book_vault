# iPhone API integration

The OpenAPI contract defines paths, request bodies, response variants and pagination. Generated Swift models live in the app target. The service protocol defines the operations available to injected clients. [OpenAPI contract](../api/openapi.yaml) · [APIClientProtocol](../../ios/BookVault/Services/Protocols/APIClientProtocol.swift)

## Session and request ownership

AuthManager submits a username and password through APIClient, persists credentials via the Keychain and restores them at launch. Authenticated JSON requests carry a bearer access token. APIClient coordinates one refresh after an unauthorized response and retries with the rotated credential. The refresh endpoint has a separate execution path so it can fail without recursively refreshing. [API client](../../ios/BookVault/Services/APIClient.swift) · [Session manager](../../ios/BookVault/Services/AuthManager.swift)

The following calls show the Swift argument labels and returned models. The caller supplies a client, book UUID and an asynchronous throwing context.

```swift
let book = try await client.fetchBook(id: bookID)
let chapters = try await client.fetchBookChapters(bookId: bookID)
let progress = try await client.fetchProgress(bookId: bookID)
```

| Flow                                                                   | Implementation to consult                                                                |
| ---------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| Library membership, book and series views                              | LibraryManager and the library methods in APIClientProtocol                              |
| Search suggestions, submitted searches, pagination and entity browsing | SearchManager and Views/Search/SearchSession.swift                                       |
| Streaming and restore state                                            | AudioPlayerManager and the stream and restore methods in APIClient                       |
| Offline downloads                                                      | DownloadManager distinguishes ready and restoring responses before requesting a transfer |
| Progress                                                               | ProgressManager, OfflineProgressStore and SyncManager                                    |
| Restore notifications                                                  | NotificationRegistrar registers the APNs token with the backend after authorization      |

Pass the API bearer credential only to the intended API origin. A production presigned media URL carries its own authorization. Omit response bodies, credentials and URL query strings from diagnostics. [Authenticated resource loader](../../ios/BookVault/Services/AuthenticatedResourceLoader.swift) · [Cover request tests](../../ios/BookVaultTests/Services/Real/CoverCacheManagerRealTests.swift)

## Contract changes

Edit the OpenAPI specification first. Run these commands from the repository root and review both generated diffs.

```bash
npm run api:validate
npm run api:generate
(cd ios && xcodegen generate)
npm run validate:full
```

Debug defaults to the local server on port 3000. BookVault-Production builds Release against the HTTPS production origin. The checked-in configurations supply API_BASE_URL to the built Info.plist. [Build configurations](../../ios/Config)
