# Book Vault UI documentation

Reconstructed screens of the shipping web app and iOS app, drawn from source (not from screenshots), arranged as flow storyboards. Built September 2026 against the state of `main` at that time.

## Files

| File                                  | What it is                                                                 |
| ------------------------------------- | -------------------------------------------------------------------------- |
| `index.dc.html`                       | Landing page linking both canvases + the findings list                     |
| `Web Flows.dc.html`                   | 17 web screens, 7 flows, at the 1280px breakpoint                          |
| `iOS Flows.dc.html`                   | 15 iOS screens, 6 flows, on a 393×852 frame                                |
| `SCREEN_MAP.md`                       | Every drawn screen → the source files it was built from                    |
| `FINDINGS.md`                         | Inconsistencies and gaps the reconstruction surfaced                       |
| `TOKENS.md`                           | The de facto visual vocabulary of both apps (colors, type, spacing, radii) |
| `UPDATING.md`                         | How to re-run a review, adjust a screen, or document a redesign            |
| `support.js`, `ios-frame.jsx`, `_ds/` | Runtime the canvases depend on. Keep them beside the .dc.html files.       |

## Viewing

Open `index.dc.html` in a browser, or open either canvas directly. The canvases are pan/zoom documents; every screen has a caption with its route or SwiftUI view name.

Each canvas exposes two tweaks (top-level component props):

- `theme`: `light` | `dark` — repaints every screen in the app's own dark palette
- `annotations`: `true` | `false` — hides the flow arrows and labels for clean captures

## Scope decisions

- Content is placeholder (invented titles, solid-color covers). Cover art in production is real imagery.
- Screens are drawn at the state described in their caption (e.g. "in library, 42% listened"). Loading, error and offline states are not drawn unless noted.
- iOS SF Symbols are approximated with simple SVG. Use the real symbol names in SCREEN_MAP.md when implementing.
- Not covered: Admin dashboard, archive-restore flows (Restores tab, RestoreButton, ArchiveStatusBadge beyond the card badge), CarPlay, privacy page.
