# Findings from the reconstruction

The September storyboards capture the screens at the time of reconstruction. The December 24 B-06 review checked the catalog, book detail, playback, browse empty states, Settings and downloaded artwork against current source.

## Catalog sorting

Web Home orders the visible catalog before taking a page of 20. Author, Narrator and Series use the alphabetically first related name or series title under the database collation. The join tables have no primary-credit field. The selected credit appears first on the card. Books missing that credit come first, followed by named credits, with ties ordered by book title and ID. Changing the sort starts on page one.

On an isolated PostgreSQL database, Chrome displayed the expected IDs on both pages under all four sorts (24 visible books, one hidden). The fixture included missing credits, multiple credits, duplicate titles and shared sort keys. Next Page retained the sort, and changing sort on page two returned to page one. The public books endpoint still serves title order by default and reports `appliedSort` for Recently Added.

## Web appearance and accessibility

The table gives WCAG text contrast ratios measured from computed foreground and background colors on the rendered Next.js pages in desktop Chrome at 1200 × 900. Theme selection used the app's light and dark classes. The playback fixture supplied two chapters. Small text needs at least 4.5:1.

| Text and surface                                       | Theme | Before |   After |
| ------------------------------------------------------ | ----- | -----: | ------: |
| Book grid and Browse Series empty headings on the page | Dark  | 1.13:1 | 20.13:1 |
| Book grid empty-state hint on the page                 | Dark  | 4.16:1 |  7.93:1 |
| Back on the book detail header                         | Dark  | 3.43:1 |  6.98:1 |
| Metadata label on the detail card                      | Dark  | 1.94:1 |  5.78:1 |
| Metadata value and chapter heading on their cards      | Dark  | 1.21:1 | 14.68:1 |
| Duration on the current chapter                        | Light | 2.33:1 |  6.94:1 |
| Duration on a hovered chapter                          | Light | 2.31:1 |  6.87:1 |
| Duration on the current chapter                        | Dark  | 2.33:1 |  9.97:1 |
| Duration on a hovered chapter                          | Dark  | 2.31:1 |  7.00:1 |

- Authors and Narrators use the same empty-state colors as Series. The category page already had dark variants.
- Chapter controls expose the current chapter and have an inset keyboard focus outline. Loading, empty and failed chapter responses were exercised. A rendered BookGrid loading fixture exposed “Loading books” and disabled pulsing under reduced motion.
- Settings exposes Light, Dark and System as named choices with a pressed state. Chrome verified that selecting Light from Dark updates the selected button and the document theme. The back link now reads “Back to Home” and opens `/`.
- Book detail and Library still have a Back header below the global header. The Back button drops its trailing margin when it is the only child. Consolidating navigation headers is a separate layout decision.

The combined branch also passed the seeded sign-in → search → detail → player → library flow in Chromium and Playwright WebKit. That run exposed local cover requests returning HTTP 401 when fetched by the server-side image optimizer. Local cover URLs now load in the authenticated browser session. Both engines decoded a 2560 × 2560 cover from the local image endpoint in the search results for _A Darker Shade of Magic_. Presigned S3 covers retain image optimization. Desktop Safari itself and screen-reader announcements remain device checks.

## Downloaded artwork on iOS

`DownloadedBookRow` reads artwork from the book-ID cover cache and falls back to the local download JPEG. Missing or unreadable artwork uses the book symbol. The 50-point square thumbnail is decorative for VoiceOver because the row already includes the title. The generic iOS device build passed. Visual confirmation with cached, file-only and missing artwork on a device remains open.

## Cross-platform design decisions

- **Navigation and discovery.** iOS now has Catalog, Library, Downloads and Settings tabs. Search opens from Catalog and focuses its field on entry. Search includes browse shortcuts, and online Downloads links to Restore Requests. Web Settings is in the user menu. The [earlier simulator capture](../design/ios-navigation/current-navigation.png) records the previous overflow layout.
- **Catalog controls.** Web Home offers Books/Series, a separate Browse Series link and book sorting. iOS offers Books/Series in Catalog and Library, with Recently Added available from Search. Adding the web sort menu to iOS remains a product choice.
- **Playback.** iOS gates playback and downloads on library membership. Web offers playback for available audio, or a restore control for archived audio. Web skips back 15 seconds and forward 30. iOS skips 30 seconds both ways. Web has five speed chips and iOS has a picker plus a default speed setting.
- **Progress and runtime.** Web uses Finished, percentage complete and Not Started pills, with manual progress controls. iOS uses progress overlays and a Completed ribbon. Both web cards and detail use compact runtime text such as “11h 42m”. iOS detail uses “11 hours 42 min”.
- **Presentation and copy.** Web uses raised cards and emoji for branding and theme controls. iOS uses grouped lists, grids and SF Symbols. Library empty-state actions read “Browse Books” on web and “Browse Catalog” on iOS. Login branding uses “Book Vault” on web and “BookVault” on iOS. Aligning density, iconography or terminology calls for a product decision.
- **Archive indicators.** The compact web book-card badge uses a snowflake and tooltip. The reconstruction raised the question of a visible legend.
