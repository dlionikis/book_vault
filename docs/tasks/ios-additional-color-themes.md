# feat(ios): Add more app color themes

Status: Implemented and verified locally on the iPhone 17e simulator (iOS 27.0), December 20, 2026.

## Request

Add more selectable app color themes to BookVault iOS.

## Scope

Extend the appearance settings with selectable palettes that work with System, Light, and Dark.

## Palette choices

Settings → Appearance offers the following accent colors. Links, progress fills, and selected controls use the palette. The Now Playing background blends the accent with its companion color. Errors, warnings, and completion indicators keep their semantic colors.

| Palette                | Light accent | Dark accent | Player gradient companion |
| ---------------------- | ------------ | ----------- | ------------------------- |
| Classic Blue (default) | `#1556A2`    | `#8AC5FF`   | Purple                    |
| Forest                 | `#146047`    | `#84DBAF`   | Teal                      |
| Plum                   | `#763B80`    | `#E5AAED`   | Pink                      |
| Copper                 | `#874419`    | `#FFBB88`   | Yellow                    |

The local `selectedPalette` preference is independent of the existing `selectedTheme` appearance preference. An absent or unrecognized palette selects Classic Blue.

## Starting points

- `ios/BookVault/Services/ThemeManager.swift`
- `ios/BookVault/Views/Settings/SettingsView.swift`
- `ios/BookVault/BookVaultApp.swift` applies the active palette and native control tint to the window.

## Acceptance criteria

- [x] Users can select multiple additional color themes from Settings and see the selection applied immediately.
- [x] Theme colors are applied consistently across Library, Browse, book details, Now Playing, tabs, settings, and sheets.
- [x] Text, controls, progress indicators, and selected/disabled states remain legible in supported light/dark appearances.
- [x] Theme selection persists across relaunch and works offline.
- [x] Existing System/Light/Dark selections retain their meaning and survive upgrade; missing or unrecognized stored values fall back safely.
- [x] Validate palette persistence and visually review representative screens in supported appearances.

## Validation

- The baseline `ThemeManagerRealTests` run passed all 16 tests before implementation. The updated run passed 20 theme tests and six accessibility identifier tests.
- The contrast tests cover accent text on system and grouped backgrounds, text on filled controls (4.5:1 minimum), and playback progress against its cover-art track (3:1 minimum) in light and dark appearances.
- Five `PaletteUITests` passed. They select Copper in offline Settings, check the rendered speed-sheet button immediately, and confirm both preferences after relaunch. Separate tests sample the real button colors on the Forest and Plum speed sheets and the offline Forest book detail.
- Reviewed eight simulator screenshots attached by the UI tests, covering Copper Settings and the Browse tab, Forest Library and book detail, and the player and speed sheet in both light and dark appearances. The Browse fixture shows the retry state for category counts because it has no backend credentials.

## Backward compatibility

Keep this change local to the iOS app unless a concrete need emerges. Preserve existing preference values and API behavior for released clients. No backend dependency, data reset, or forced update.
