# iPhone app architecture

BookVault has a SwiftUI phone window and a CarPlay template scene. Both use the same authenticated session, current book and audio player. The iPhone deployment target is iOS 17. The app, unit tests and UI tests use Swift 6 with complete concurrency checking. [Project specification](../../ios/project.yml)

## Source ownership

| Location under ios/BookVault                                 | Responsibility                                                                                                               |
| ------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------- |
| BookVaultApp.swift                                           | Installs the application delegate, starts progress sync, applies appearance and retries deferred Keychain reads when active. |
| ContentView.swift                                            | Selects the session screen, owns the main tabs and presents restore notification destinations.                               |
| Views/Books, Library, Downloads, Search, Settings            | Phone routes. Browse supplies the entity lists reached from Catalog search.                                                  |
| Components, Views/Components, Views/Player, Views/NowPlaying | Shared controls, mini-player, full player and chapter list.                                                                  |
| Services and Services/Protocols                              | Stateful managers, networking, persistence and injectable interfaces.                                                        |
| Generated/Models                                             | Swift representations generated from the server contract.                                                                    |
| CarPlay                                                      | Scene delegate, template coordinator, rows, image loading and Now Playing controls.                                          |
| Support                                                      | Accessibility identifiers and deterministic UI-test launch fixtures.                                                         |

## Navigation and session lifetime

An authenticated cold launch opens My Library. Catalog, Library, Downloads and Settings keep their positions through connectivity changes. Search opens from either Catalog mode. Its empty state links to Recently Added, Authors, Narrators and Categories. Downloads leads to Restore Requests online. The standalone Browse screen is retained in source.

AuthManager restores session credentials from the Keychain. Locked-device restoration can be deferred until the scene becomes active. TokenRefreshCoordinator serializes overlapping refreshes from API and authenticated audio requests. Expired sessions and unavailable network connections take different paths. [Session manager](../../ios/BookVault/Services/AuthManager.swift) · [Refresh coordinator](../../ios/BookVault/Services/TokenRefreshCoordinator.swift)

## Playback, downloads and offline data

AudioPlayerManager owns AVPlayer, position updates, interruptions, remote commands and the current book. ChapterManager and SleepTimerManager handle chapter boundaries and timer behavior. The phone and car observe the same playback state. [Audio player](../../ios/BookVault/Services/AudioPlayerManager.swift)

DownloadManager manages background URLSession tasks. AppDelegate hands background session completion back to the manager. The delegate moves completed files during the system callback before publishing completion. StorageManager indexes downloaded audio under Documents/downloads. CoverCacheManager maintains local artwork. LibraryCacheManager stores a user-scoped metadata snapshot. Cached metadata alone does not establish local playability. OfflineProgressStore records pending progress and SyncManager reconciles it when connectivity returns. [Download manager](../../ios/BookVault/Services/DownloadManager.swift) · [Progress sync](../../ios/BookVault/Services/SyncManager.swift)

## CarPlay lifecycle

The XcodeGen scene manifest enables concurrent phone and CarPlay scenes. SwiftUI installs its phone scene delegate. CarPlaySceneDelegate forwards connection events to CarPlayCoordinator, which checks session restoration before choosing a sign-in or library template. CarPlayLibraryProvider supplies Library, Series and Downloaded rows. CarPlayImageProvider supplies artwork. The system Now Playing template uses the shared media session. [CarPlay sources](../../ios/BookVault/CarPlay) · [Provider and coordinator tests](../../ios/BookVaultTests/CarPlay)

## Test entry points

BookVault runs unit tests, including injected API clients, URLProtocol fixtures and temporary storage directories. BookVault-UITests exercises real navigation and layout. Its seeded catalog flows require a local server. Its offline library and Now Playing harnesses can run independently. [Validation commands](../testing.md) · [UI-test fixtures](../../ios/BookVault/Support)
