//
//  UITestEnvironment.swift
//  BookVault
//
//  Launch-argument hooks that put the app in a deterministic state for UI tests.
//

#if DEBUG && targetEnvironment(simulator)
import AVFAudio
#endif
import Foundation

/// Detects the `--uitesting` launch argument and exposes the resets UI tests need.
///
/// UI tests must start from a known state. Two behaviours otherwise make
/// assertions unreliable:
///
/// - A restored keychain session skips the login screen, so a test that expects
///   to log in finds the tab bar instead.
/// - `ContentView` auto-loads the most recently played book into the mini player
///   on launch, so "the mini player appears after playback starts" would pass
///   before any playback happened.
///
/// Both are suppressed only under the launch argument, so shipping behaviour is
/// untouched. See docs/archive/completed-plans/ios-ui-testing-plan.md.
enum UITestEnvironment {
    /// True when the app was launched by the XCUITest suite.
    static let isActive = ProcessInfo.processInfo.arguments.contains("--uitesting")

    #if DEBUG && targetEnvironment(simulator)
    static var usesLibraryFixture: Bool {
        isActive && ProcessInfo.processInfo.arguments.contains("--harness-library")
    }

    static var startsOffline: Bool {
        ProcessInfo.processInfo.arguments.contains("--harness-offline")
    }
    #endif

    /// Keep the simulator fixture's metadata and audio out of the user's Library.
    static var libraryStorageRoot: URL {
        #if DEBUG && targetEnvironment(simulator)
        if usesLibraryFixture {
            return FileManager.default.temporaryDirectory.appendingPathComponent("offline-library-fixture", isDirectory: true)
        }
        #endif
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// Skip restoring a keychain session so the login screen is always shown.
    static var shouldResetSession: Bool { isActive }

    /// Skip the launch-time mini-player auto-load so playback assertions are real.
    static var shouldSkipInitialBookLoad: Bool {
        #if DEBUG && targetEnvironment(simulator)
        if usesLibraryFixture, startsOffline { return false }
        #endif
        return isActive
    }

    /// Skip the push-authorization request. Its system alert is a Springboard window
    /// that steals taps from the app, so leaving it enabled makes every flow flaky.
    static var shouldSkipPushAuthorization: Bool { isActive }

    /// Suppress password AutoFill for simulator login tests.
    ///
    /// `.username`/`.password` are correct for shipping - they enable password
    /// autofill - but they make iOS present a "Save Password?" sheet after a
    /// successful login. That sheet lives in a separate window above the app and
    /// blocks interaction with every element beneath it, and it cannot be reliably
    /// dismissed from the test process: tapping "Not Now" synthesizes an event but the
    /// sheet stays up. Suppressing the trigger is deterministic; dismissing it is not.
    static var shouldDisablePasswordAutofill: Bool { isActive }

    /// Render `NowPlayingView` against mock data as the root view, bypassing
    /// login and playback.
    ///
    /// The player's layout can only really be checked by looking at it, and
    /// reaching it normally needs a backend, a session and an audio stream.
    /// This puts the real view on screen with no network so a test can
    /// screenshot it. Gated on the launch argument, so shipping is untouched.
    static var shouldShowNowPlayingHarness: Bool {
        isActive && ProcessInfo.processInfo.arguments.contains("--harness-now-playing")
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Seeds the same disk caches used by Library and local playback. A fixed ID
/// keeps repeated simulator launches from accumulating test downloads.
@MainActor
enum LibraryPlaybackFixture {
    /// Fixture requests must never read or refresh a simulator user's real session.
    struct EmptyKeychain: KeychainStoring {
        func read(key _: String) -> KeychainReadResult { .notFound }
        func save(key _: String, value _: String) throws {}
        func delete(key _: String) {}
    }

    static func prepare() throws {
        let book = Book.mockScreenshot
        let cached = LibraryBook(
            id: UUID(uuidString: "BEEF0000-0000-4000-8000-000000000002")!,
            asin: book.asin, title: book.title, publisherSummary: book.publisherSummary,
            runtimeMinutes: book.runtimeMinutes, publisher: book.publisher, authors: book.authors,
            narrators: book.narrators, series: book.series, categories: book.categories, addedAt: Date()
        )
        let metadataOnly = LibraryBook(
            id: UUID(uuidString: "BEEF0000-0000-4000-8000-000000000003")!,
            asin: "B000FIX003", title: "Library Metadata Only",
            authors: book.authors, addedAt: Date()
        )
        LibraryCacheManager.shared.saveLibrary(books: [cached, metadataOnly])
        let storage = StorageManager.shared
        let url = storage.audioFilePath(for: cached.id.uuidString, extension: "caf")
        let format = AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8000)!
        buffer.frameLength = buffer.frameCapacity
        buffer.floatChannelData![0].update(repeating: 0, count: Int(buffer.frameLength))
        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            for _ in 0 ..< 90 { try file.write(from: buffer) }
        }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        storage.addToMetadata(book: cached.asBook, fileSize: Int64(size), fileExtension: "caf")
        if UITestEnvironment.startsOffline {
            OfflineProgressStore.shared.updateFromServer(
                bookId: cached.id.uuidString, position: 12, completed: false, lastPlayed: Date()
            )
        } else {
            AudioPlayerManager.shared.loadForMiniPlayer(book: cached.asBook)
        }
    }
}
#endif
