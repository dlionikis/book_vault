# iOS mini-player review

## Tab accessory (IOS-02)

Book Vault uses the native tab bottom accessory on iOS 27 and later. A single accessory follows the four tabs and their pushed destinations. The conditional `isEnabled:` overload lets the first book appear without replacing the tab view or resetting a navigation stack. iOS 17 through 26.x use the existing insets inside scrollable destinations. The original accessory API shipped in 26.0 and the conditional overload shipped in 26.1.

The expanded accessory shows cover, title, author and a separate play/pause button. At accessibility text sizes it gives the title the available line. The inline layout omits artwork and author. The full title remains the accessible name of the Now Playing button.

### Measurements on December 24, 2026

Baseline `a8102fe`, Xcode 27.3 (27C47), iOS Simulator SDK 27.3, deployment target 17.0. Debug on iPhone 17e, iOS 27.0 (24A434), portrait, 390 × 844 points. The disk-backed Library fixture supplied a cached book and local silent audio. A loopback HTTP fixture supplied twelve browse rows and a detail response for each browse type. Measurements are accessibility frames in window points.

| State                         | Per-screen inset                                                                                    | Native tab accessory                                                                                          |
| ----------------------------- | --------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Catalog, title button         | x 16, y 711, 302 × 40                                                                               | x 25, y 707, 288 × 44                                                                                         |
| Catalog, play/pause           | x 330, y 709, 44 × 44                                                                               | x 321, y 707, 44 × 44                                                                                         |
| Catalog tab button            | Top y 765                                                                                           | Top y 765                                                                                                     |
| Search with software keyboard | Play/pause rose to y 464                                                                            | Play/pause stayed at y 707 behind the keyboard, whose top was y 560. Typing and Cancel worked.                |
| Populated Authors list        | Last row ended at y 680.7. The immediate hittability check after pushing detail failed on this run. | Last row ended at y 685, 22 points above play/pause. Narrators and Categories produced the same measurements. |

From Catalog → Search, all four shortcuts opened. Authors, Narrators and Categories each exposed a single play/pause control and opened their populated detail screen. Recently Added retained the player. The Accessibility Large offline screen scrolled its Downloads action above the player. Starting local playback, opening Now Playing, following its title to cached book detail and closing detail returned to the playing book. The current four-tab layout has no More destination.

A temporary build exercised placements that the portrait route normally leaves inactive. Selecting the legacy inset on this simulator passed the same hide, restore and playback test. Enabling scroll minimization and scrolling Settings reported the native inline placement. Its title measured x 94, y 770, 212 × 44, and play/pause measured x 314, y 770, 44 × 44. Tapping play changed its label to Pause. Tapping the title opened Now Playing. The shipping build keeps the system's default minimization behavior.

## Dismissal (B-12)

Press and hold the book title or cover and choose **Hide Mini Player**. **Settings → Playback → Show Mini Player** lets listeners hide or restore it using a standard switch. The accessibility tree exposes its name and on/off value. Playback continues while hidden. The preference applies to subsequent books and launches. A new installation or an upgrade without a saved preference shows the player by default.

## Verification

- All six `MiniPlayerUITests` passed with a loopback fixture providing login, library and playback responses. These tests start from the login screen, open a book from Library, start playback, dismiss Now Playing and navigate back. Coverage includes the empty state, sheet presentation, independent controls, tab spacing and the final library row.
- The offline fixture started local playback, hid the player from the title's context menu, restored it in Settings and paused the same book. The Restores push, disconnect and reconnect flow passed. Landscape controls independently started playback and opened Now Playing.
- The offline layout cleared the player at default and Accessibility Large text sizes. The existing Copper palette test passed on Search with its shortcuts and Catalog selection intact.
- All nine `PlaybackSettingsTests` passed, including reloading the visibility preference after both hide and restore.

To repeat the UI flows against a local Debug backend, provide a login with a playable library book and populate Authors, Narrators and Categories. The browse test opens detail when rows are present. With empty lists or an unavailable backend it can only exercise the list screen.

```sh
xcodebuild test -project ios/BookVault.xcodeproj -scheme BookVault-UITests \
  -destination 'id=CD22663A-89F3-4EA1-8C0D-F6FE48AF0100' \
  -derivedDataPath /tmp/bv-mini-player-review -parallel-testing-enabled NO \
  -only-testing:BookVaultUITests/MiniPlayerUITests \
  -only-testing:BookVaultUITests/OfflineLibraryUITests
```

Manual checks remain for a spoken VoiceOver traversal and long-press or switch activation, an actual iOS 17 device and an iOS 26.1 runtime. The simulator exercises a local playback session. Lock Screen controls and Bluetooth route continuity need a phone.

### iOS 26.2 compatibility

On an iPhone 16e running iOS 26.2, chapter seeking and sign-in controls passed. Pressing and holding the native accessory's title did not expose the Hide Mini Player menu. A second trial with a standard Menu primary action also failed to open book details. The inset on that same runtime opened cached details, hid and restored the controls, and preserved playback. Use the inset throughout iOS 26 and the native accessory starting with the verified iOS 27 family.
