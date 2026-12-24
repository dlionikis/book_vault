# iPhone features and regression surfaces

| Surface                | Reader behavior                                                                                                    | Code owner                                                                 |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------ | -------------------------------------------------------------------------- |
| Catalog and Search     | Switch between Books and Series, submit a search or follow Recently Added, Authors, Narrators and Categories.      | Views/Books, Views/Search, Services/SearchManager.swift                    |
| My Library             | Opens on an authenticated cold launch and can display cached library metadata offline.                             | ContentView.swift, Views/Library, Services/LibraryCacheManager.swift       |
| Downloads and restores | Track transfers, open downloaded books offline and visit Restore Requests when online.                             | Views/Downloads, Services/DownloadManager.swift                            |
| Player                 | Open the full player from the mini-player. Seek within the active chapter or book. Open chapters and book details. | Views/Player, Views/NowPlaying, Services/AudioPlayerManager.swift          |
| Sleep timer            | Pause after a duration or at the chapter boundary chosen when the timer was armed.                                 | Services/SleepTimerManager.swift                                           |
| Settings               | Change appearance, palette, app icon, playback and storage preferences.                                            | Views/Settings, Services/ThemeManager.swift, Services/AppIconManager.swift |
| CarPlay                | Browse Library, Series and Downloaded templates and control the same audio session as the phone.                   | CarPlay/CarPlayCoordinator.swift, CarPlay/CarPlayNowPlaying.swift          |

Test a downloaded book and a streamed book separately. Local files, authenticated API streams and signed media URLs exercise different loading paths. Lock-screen playback, headset controls, interruptions and background transfer relaunch require a phone for representative validation. [Architecture](architecture.md) · [Current review](../plans/ios-current-standards-review.md)
