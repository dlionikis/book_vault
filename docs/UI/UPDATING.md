# Re-running a review or updating these docs

## Re-review after code changes

1. Diff the source paths in `SCREEN_MAP.md` since the last review (the table lists exactly which files each screen depends on).
2. For each changed file, open the matching screen in the canvas and update the markup. Both canvases are single HTML files; each screen is a self-contained block with an HTML comment above it (`<!-- 4c Book detail · in library -->`).
3. Repeated pieces (web global header, iOS tab bar, iOS mini player) are literal copies per screen, so a change to the shell needs a find-and-replace across the file. Search for `📚 Book Vault` (web header) or `>More</span>` (iOS tab bar) to find every instance.
4. Re-check `FINDINGS.md` and strike what has been fixed; add the date to the top of `README.md`.

## Adjusting a single screen

- Colors: the web canvas defines the Tailwind palette as CSS variables on `.bv` / `.bv.dark` in the `<style>` block at the top; the iOS canvas does the same on `.ios` / `.ios.dark`. Change a variable to repaint everywhere; use a literal hex only for things that are genuinely one-off in the source (e.g. `#2563eb` blue-600 buttons, which are the same in both modes).
- Placeholder content lives in the `renderVals()` of the logic class at the bottom of each file (books, chapters, authors, downloads). Edit the arrays, not the markup.
- Screen frames are fixed to 1280px (web) and 393×852 (iOS). Keep them; the flows read as storyboards because every screen is the same size.

## Capturing screenshots

Set the `annotations` tweak to `false`, then capture any single screen block. In dark mode set `theme` to `dark` first. The iOS keyboard on the two Search screens is part of the frame component (`ios-frame.jsx`) and is toggled with the `keyboard` attribute on that screen's `<x-import>`.

## Documenting a redesign

Keep these canvases as the "before". Create sibling files (`Web Flows v2.dc.html`, `iOS Flows v2.dc.html`) rather than editing in place, and mirror the flow numbering (01 Sign in, 02 Home/Catalog, 03 Browse, 04 Book → Player, 05 Library, 06 Search, 07 Settings) so before/after screens line up. If the redesign adopts a shared design system, start `TOKENS.md` over with the target tokens and keep the current one as `TOKENS-legacy.md`.

## Dependencies

- `support.js` — runtime that renders `.dc.html` files. Must sit beside them.
- `ios-frame.jsx` — the phone frame (status bar, dynamic island, home indicator, keyboard). Loaded by `iOS Flows.dc.html` via `<x-import from="./ios-frame.jsx">`.
- `_ds/` — the Broadsheet stylesheet + bundle used only for the canvas chrome (captions, headings, arrows), not for the app screens.

Nothing is fetched from the network except the design-system fonts referenced by `_ds/…/styles.css`; the canvases still render without them.
