# iOS accessibility, layout and localization review

Reviewed December 24, 2026 against `a8102fe`. Measurements used the iPhone 17 simulator `DC6D53EB-37AF-4B3B-A777-99EC1561AAD4`, iOS 27.0 (24A434), Xcode 27.3 (27C47), Debug, English. The full-player harness renders the production SwiftUI views with a fixture book, chapters and an in-memory seek completion. The main window measures 402 × 874 points in portrait and 874 × 402 in landscape.

## IOS-03 and IOS-04 · Seeking, controls and reading size

| Scenario                                       | Baseline                                                                                                                                                                                                                           | Result                                                                                                                                                                                                                                                                                                       |
| ---------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Named accessibility elements and touch targets | The chapter picker was 14.3 pt high, the book link 24 pt, chapter transport 32 × 25.7 pt and skip buttons 37.3 × 40.7 pt. Sleep and speed were under 38 pt high. The decorative cover placeholder had a separate “Bookmark” label. | Title, chapter, both skip buttons, both chapter buttons, play/pause, sleep and speed expose named buttons. Interactive labels include their 44 pt minimum target. The decorative cover is hidden from assistive technology.                                                                                  |
| Largest accessibility size (AX5)               | A one-line title showed “The Last C…”. The chapter title occupied 26 pt of width. Both timeline timestamps were truncated. Sleep began at y = 879 pt and speed at y = 882 pt, beyond the 874 pt window with no way to scroll.      | The player scrolls, reduces the cover, and wraps the title, author and chapter. Chapter metadata and the whole-book remaining time have their own lines. The test checks the chapter title has over 250 pt width and over 60 pt height, reaches speed, selects 1.25×, and applies it.                        |
| Landscape                                      | Speed began at y = 408 pt in a 402 pt window.                                                                                                                                                                                      | The user can scroll to player controls, open the speed sheet, select a preset and apply it. The sheet scrolls independently and reflows the preset grid. Standard portrait retains the anchored controls and is covered by the original layout checks.                                                       |
| Forced right-to-left layout                    | The elapsed label and filled part of the track began on the right. A physical tap one-quarter from the **left** sought to 7:32 of 30:05, the opposite position from the rendered track.                                            | The media track, timestamps and transport keep a consistent physical time direction. The surrounding options mirror. The RTL test checks both orders and the elapsed value after a physical quarter-track tap.                                                                                               |
| Adjustable timeline                            | Both chapter and chapterless timelines already exposed a spoken elapsed/total value and a 44 pt hit area.                                                                                                                          | Tests retain the 30-second increment/decrement, clamping and unavailable-duration behavior. The UI checks tap near the upper edge inside chapter two, verify chapter offsets, and drag halfway in a chapterless book. The chapterless fixture also checks the playing label and unavailable chapter actions. |

The previous/next chapter symbols were already named. The skip and play/pause actions now have explicit labels. Playback Speed exposes named increment, decrement and slider controls. “1.25×” stays distinct from “1.2×” on both the full player and its picker.

## IOS-06 · Rendered contrast

These ratios are for the actual chapter caption on the player gradient. Each cell gives **before → after**. Each of the 16 combinations used the simulator's Increase Contrast setting and an explicit app palette and appearance.

| Palette      | Light       | Light, increased | Dark        | Dark, increased |
| ------------ | ----------- | ---------------- | ----------- | --------------- |
| Classic Blue | 3.98 → 5.59 | 3.92 → 6.34      | 6.33 → 8.25 | 5.86 → 10.06    |
| Forest       | 4.30 → 5.73 | 4.04 → 6.53      | 6.17 → 8.92 | 6.07 → 11.07    |
| Plum         | 4.19 → 5.90 | 4.09 → 6.74      | 6.25 → 8.10 | 5.84 → 9.93     |
| Copper       | 4.38 → 5.64 | 3.96 → 6.37      | 5.89 → 8.89 | 5.85 → 11.10    |

The previous inactive track measured **1.18–1.73:1** against the surrounding background. Its outline now measures **6.05–12.59:1**. The registered accent still fills the elapsed section. The thumb has a contrasting rim. The lowest sampled author and title contrasts improved from 4.34 and 6.62 to 6.28 and 9.73, respectively. The player now blends the palette surface into its canvas. Increase Contrast further separates text from these opaque surfaces.

To reproduce, launch the app with `--uitesting --harness-now-playing -selectedPalette forest -selectedTheme Light`. Repeat with `classic`, `plum`, `copper` and `Dark`. Set Increase Contrast with `xcrun simctl ui "$id" increase_contrast enabled` or `disabled`, wait for the chapter caption, and capture using `xcrun simctl io "$id" screenshot player.png`.

Samples used 1206 × 2622 sRGB PNGs. Within the chapter-title glyphs, take near-solid accent pixels (±1 RGB unit per channel), compare with the background 10 points above the caption center in the same column, and report the lowest ratio. For the inactive track, use the strongest track stroke in the column at x = 230 pt and the background 12 pt below its center. For title and author, use full-coverage glyph interiors and the adjacent background. Ratios use linear sRGB relative luminance, (lighter + 0.05) / (darker + 0.05). The review thresholds were 4.5:1 for normal text and 3:1 for the slider boundary.

For opaque surfaces, the role matrix checks primary text, secondary text and accent against both canvas and list-row surface, in both appearance and contrast modes for each palette (96 pairs). Computing these roles from the registered sRGB assets and mix weights gave a minimum of 5.13:1 in standard contrast and 6.12:1 in increased contrast. The unit test exercises the production role resolver. The chapter matrix above additionally checks compositing on the actual screen.

The standard-contrast UI suite also opened Copper Light offline Settings, changed and persisted the palette, opened catalog search, selected Library in Forest Dark, and opened the cached book details and its play button. The native glass tab labels measured 6.74:1 for selected Settings and 18.70:1 for unselected Catalog on the Settings screenshot. On Library, selected Library measured 10.77:1 and unselected Catalog 9.20:1. These are settled-state samples of the caption glyph against the local material immediately below it. The keyboard, transitions, moving content behind glass, and other OS material implementations can change that backdrop.

The playback-speed sheet's Apply text measured 7.52:1 in Forest Light and 11.30:1 in Plum Dark, with both contrast settings. The UI suite also selected a preset and checked reachability of Apply at AX5 and in landscape. In Classic Light with Increase Contrast, the chapterless sleep sheet's disabled End of Chapter caption measured 2.80:1. The button exposes its disabled state, and the list footer explains that the book has no chapter information. The 4.5:1 criterion for active body text excludes inactive controls.

## IOS-09 · Localization and speech

- The browse row previously announced “1 books” while displaying “1 book”. Settings also displayed “1 books”. Browse rows, book-count headers, series cards and Settings now use the English one/other rule in [BookCounts.xcstrings](../../../../ios/BookVault/BookCounts.xcstrings). Tests exercise zero, one and two.
- Book details previously displayed “1 minutes”. The detail view, timer presets and spoken durations now use Foundation unit formatting. The sleep timer formats the actual deadline directly instead of assembling speech from the digits of its displayed clock. Countdown tests cover one second, one minute plus one second, and one hour plus one second.
- Remaining-book minutes keep the existing round-up behavior, including 59:59 becoming one hour. Speed values retain both fractional digits when needed. Foundation supplies unit names and number formatting. The RTL check used English with forced RTL layout, so it measures geometry and gestures. Native Arabic/Hebrew translation and speech review remain open.
- The app still has English-only copy outside the reviewed paths, including manually composed messages in downloads and some CarPlay views. The book-count catalog covers its named table only. A full translation inventory and translated layouts require a target language.

## Focused validation

Forty unit tests passed across Now Playing, theme roles/persistence and series ownership labels, including the German Foundation duration check. All 16 Now Playing and Palette UI tests passed together at standard contrast. The chapterless player and two player/speed-sheet tests also passed with the simulator's actual Increase Contrast setting enabled. SwiftLint passed in strict mode. The parent integration run owns the full repository gate.

## Repeating the focused checks

Use a dedicated derived-data directory and disable parallel testing to keep the run on one simulator. From the repository root:

```bash
id=DC6D53EB-37AF-4B3B-A777-99EC1561AAD4
ddir=$(mktemp -d)
args=(-project ios/BookVault.xcodeproj -destination "platform=iOS Simulator,id=$id"
      -derivedDataPath "$ddir" -parallel-testing-enabled NO)
xcodebuild test "${args[@]}" -scheme BookVault \
  -only-testing:BookVaultTests/NowPlayingViewTests \
  -only-testing:BookVaultTests/ThemeManagerRealTests \
  -only-testing:BookVaultTests/SeriesGridItemOwnershipTests
xcodebuild test "${args[@]}" -scheme BookVault-UITests \
  -only-testing:BookVaultUITests/NowPlayingLayoutUITests \
  -only-testing:BookVaultUITests/PaletteUITests
```

Use standard contrast for the second command because the existing Settings and Library tests assert specific standard-contrast fills. For the increased-contrast subset, set the simulator setting to enabled and run the chapterless drag case, Forest Light player/sheet and Plum Dark player/sheet. Restore the prior setting afterwards.

## Physical-device walkthrough still open

The simulator provides evidence about the accessibility tree, geometry, rendered pixels and seek callbacks. A listener using VoiceOver or Voice Control with real audio has further acceptance checks:

1. With VoiceOver enabled on a phone, open the full player from the mini-player and from book detail. Traverse by swiping and exploring by touch, including the title, chapter picker, timeline, play/pause, both skips, sleep and speed. Confirm logical focus order, intelligible action names, and focus return after dismissing each sheet.
2. Play a multi-chapter book and a chapterless book. Swipe up/down on the timeline. Confirm the spoken elapsed/total, audible ±30-second movement, clamping, and chapter offset. Check a paused book and unavailable duration. At the end of the book, verify the announcement and the actual playback position agree.
3. With Voice Control, use Show Names and Show Numbers. Activate play, pause, each skip, chapters, sleep timer and speed. Exercise timeline adjustment by voice and grid gestures, and verify the audible result. Record which phrases the OS accepts and whether ambiguous names require a number.
4. Repeat the time-sensitive actions at AX5 in landscape with Increase Contrast. Check the armed countdown, long chapter names, followed by dismissal and focus recovery. Physical speech output, voice command recognition, live playback and minimum-iOS behavior remain unverified here.
