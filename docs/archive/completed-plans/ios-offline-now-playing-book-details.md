# fix(ios): Open Library book details offline from Now Playing

> **Archived December 23, 2026:** Completed implementation or dated validation record. See the [documentation audit](2026-12-review/documentation-audit-2026-12.md) for current dispositions.

Status: Implemented and validated on the iOS simulator.

## Problem

While offline, tapping a book in Library already opens its details correctly. Tapping the book title in Now Playing fails to show those details through the book detail overlay that animates up from the bottom.

## Scope

Make book details available offline for all books in the user's locally synced Library, including books whose audio has not been downloaded. Fix the Now Playing title navigation while preserving the existing sheet presentation and playback behavior.

## Starting points

- `ios/BookVault/Views/Player/NowPlayingView.swift`: `openBookDetail` routes through DeepLinkManager.
- `ios/BookVault/Views/Books/BookDetailLoader.swift`: resolves online details through APIClient and reads the signed-in user’s Library cache when offline.
- `ios/BookVault/Views/Library/LibraryView.swift`: passes `libraryBook.asBook` directly to BookDetailView.

## Acceptance criteria

- [x] With Library synced, enable airplane mode, play a downloaded Library book, and tap its title in Now Playing: the book detail overlay opens with available cached metadata and can be dismissed normally.
- [x] Cached details work for all locally synced Library books, without requiring an audio download or a prior visit to each detail page.
- [x] Verify cold launch offline as well as losing connectivity during playback.
- [x] Existing Library-to-detail navigation and online detail loading continue working.
- [x] Navigation does not interrupt playback or cause duplicate/broken sheet presentation.
- [x] A book absent from local metadata gets a clear offline/unavailable state without an indefinite spinner.
- [x] Add focused regression coverage for cached and network detail resolution and validate the real title-to-overlay flow.

## Backward compatibility

Existing released iOS clients must continue working with the backend. Preserve existing API contracts and previously persisted Library/download data; any cache evolution must read existing cache data safely. No forced client update or cache reset.

## Validation

Five resolver tests cover synced metadata without downloaded audio, fresh online details, loss of connectivity during a request, a missing offline book, and a server-reported missing book. The UI tests run the real player with a local audio file and inject connectivity changes on the simulator. They tap the title, inspect the detail sheet, dismiss it, and verify playback is still active on both an offline launch and a disconnect during playback.

Replaying the same cold-launch flow with the original loader opened the sheet but failed to display the book detail view. The updated loader passed that assertion.
