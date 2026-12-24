# Findings from the reconstruction

Observations made while rebuilding the screens from source. Ordered roughly by how much they would matter in a redesign.

## Structure

1. **iOS tab overflow.** `ContentView.swift` declares seven tabs (Catalog, Browse, Search, Library, Downloads, Restores, Settings). UIKit shows the first four plus a system "More" tab, so Downloads, Restores and Settings are one level deep behind a list the app does not design. Offline mode replaces Catalog/Browse/Search with Offline and hides Restores. The four visible tabs are Offline, Library, Downloads, and Settings. [Simulator captures](../design/ios-navigation/current-navigation.png)
2. **Series browsing lives in different places.** Web: a "Browse Series" button on Home plus `/browse/series`. iOS: only the Books/Series segmented control on Catalog and Library (`BrowseView` deliberately omits Series).
3. **Play gating differs.** iOS shows Play and Download only after the book is in the library (`BookDetailView`, `isInLibrary`). Web always shows the fixed "Play Book" bar regardless of library state.
4. **Web has two headers stacked** on most sub-pages: the global header from `layout.tsx` and a second white bar holding only the Back button. On Book detail and Library that second bar's Back button has `mb-6` inside a `py-4` container, leaving uneven bottom space.
5. **Settings reachability.** Web: user-menu dropdown. iOS: behind More. Neither has a direct entry from the main navigation.

## Dark mode gaps (web)

Components with no `dark:` variants, so they render light-mode colors on dark cards:

- `app/books/[id]/page.tsx` metadata grid (Length / Release Date / Publisher / ASIN): `text-gray-600`, `text-gray-900`.
- `components/ChapterList.tsx`: every row (`bg-gray-50`, `bg-blue-50`, `text-gray-900`), heading, badges.
- `app/settings/page.tsx` theme buttons: the active button uses `bg-blue-50 dark:bg-blue-900/20` but its label is `text-gray-900 dark:text-white` — fine — while inactive buttons are OK; the Light card's emoji row is the only odd one. Minor.
- `components/BackButton.tsx`: `text-blue-600` with no dark variant (low contrast on `gray-900` header).
- `components/BookGrid.tsx` loading skeleton and empty state: `bg-gray-200`, `text-gray-900` only.
- `app/browse/authors|series/page.tsx` empty-state headings: no dark text color.

## Consistency

- **Skip lengths.** Web AudioPlayer: back 15s / forward 30s. iOS NowPlaying: 30s / 30s.
- **Speed options.** Web: fixed chips 0.75/1/1.25/1.5/2. iOS: a picker sheet (`PlaybackSpeedPicker`) plus a default speed in Settings; web has no default-speed setting.
- **Progress vocabulary.** Web uses "Finished / % Complete / Not Started" pills (`ProgressControls`, `ProgressStatus`). iOS uses a bar overlay and a green "Completed" ribbon (`ProgressIndicator`) with no manual mark-finished/reset UI.
- **Runtime formatting.** Web `formatRuntime` (e.g. "11h 42m" on cards, "11 hrs 42 mins" on detail); iOS `"11h 42m"` on grid and `"11 hours 42 min"` on detail. Three formats across two apps.
- **Cards vs. no cards.** Web wraps almost everything in white rounded cards with shadows (header bars, list tiles, detail, chapters). iOS uses grouped lists and bare grids. A redesign should pick one density model.
- **Emoji as icons.** Web brand mark (📚) and theme toggle (🌙 / ☀️ / 💻) are emoji, so they render differently per OS. All other web icons are Heroicons outline SVG; iOS uses SF Symbols.
- **Sort.** Web Home has a Sort dropdown (title/author/narrator/series) that sorts only the current page client-side (`app/page.tsx`). iOS has no sort.
- **Search entry.** Web: search bar on Home routes to /search. iOS: a Search tab that auto-focuses the keyboard on appear (`SearchView.onAppear`), which pops the keyboard every time the tab is selected.

## Copy

- Web Settings back link reads "← Back to Library" but routes to "/" (Home).
- Web Library empty-state CTA says "Browse Books"; iOS says "Browse Catalog"; Home calls it "All Books"; iOS tab is "Catalog".
- iOS Login title "BookVault" (one word); web "Book Vault" (two words). Web tagline "Your personal audiobook library"; iOS "Your Personal Audiobook Library".

## Data / placeholder

- iOS `DownloadedBookRow` uses a gray placeholder square instead of the cached cover (comment: "Placeholder for cover image").
- Web book cards show the archive snowflake badge only as an icon (`compact`) with a title tooltip; there is no legend.
