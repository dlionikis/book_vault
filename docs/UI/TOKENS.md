# De facto visual vocabulary

What the two apps actually use today, extracted from source. Useful as the "before" when defining a shared system.

## Web (Tailwind 3.4, `darkMode: 'class'`)

**Font.** `Arial, Helvetica, sans-serif` (`app/globals.css`). No web font loaded.

**Grounds.** Page `gray-50` / dark `gray-950`. Header + sub-header bars `white` / `gray-900` with `shadow-sm`. Cards `white` / `gray-800`, `rounded-lg`, `shadow-md` (hover `shadow-xl`). Inset panels `gray-50` / `gray-900`.

**Text.** Primary `gray-900` / `white`; secondary `gray-700` / `gray-300`; tertiary `gray-600` / `gray-400`; muted `gray-500`. Links `blue-600` / `blue-400`.

**Accent.** `blue-600` (hover `blue-700`) for every primary action, active toggle segment, active page, progress fill, avatar. `green-600` for "In Library" and "Mark as Finished". `gray-600` for secondary destructive-ish actions ("Reset", "Add Just This Book"). `red-600` for Sign out; `amber-500/90` archive badge.

**Pills.** `bg-blue-100 text-blue-800` (in progress), `bg-green-100 text-green-800` (finished), `bg-gray-100 text-gray-800` (not started), `rounded-full`.

**Type scale in use.** 30/36 bold (page titles, brand), 36/40 bold (author/series hero), 24/32 (section titles), 20/28 semibold (card headings), 18/28 semibold (book card title), 16 body, 14 secondary, 12 meta.

**Layout.** `max-w-7xl` (1280) container, `px-8` at lg. Book grid 1/2/3/4 columns at sm/lg/xl, `gap-6`. Browse entity grid 1/2/3 columns, `gap-4`. Cover aspect 2:3. Fixed bottom bars (`fixed bottom-0`, `border-t`, `shadow-lg`) for Play and AudioPlayer.

**Radii.** `rounded-md` (6) buttons/inputs, `rounded-lg` (8) cards/inputs, `rounded-xl` (12) continue banner, `rounded-full` pills/play button.

**Icons.** Heroicons v1 outline, 20–24px, `stroke-width 2`. Emoji for brand and theme toggle.

## iOS (SwiftUI, system semantic colors)

**Font.** System (SF Pro) via semantic styles: largeTitle 34, title 28, title2 22, title3 20, headline 17 semibold, body 17, subheadline 15, footnote 13, caption 12, caption2 11.

**Colors.** `.primary` / `.secondary` labels; `.blue` (system) as the accent for buttons, links, progress, selected chapter; `.green` for In Library / Completed / Downloaded; `.orange` warnings, offline, paused; `.red` destructive. Fills: `Color.gray.opacity(0.1–0.2)`, `Color.blue.opacity(0.1–0.3)`, `Color(.systemGray6)` search field, `.bar` material for the mini player. AccentColor asset is unset (defaults to system blue).

**Radii.** 4 (mini player cover), 6 (download row cover), 8 (grid covers, pills), 10 (search field, shortcuts), 12 (detail cover, detail buttons, chapter rows), 16 (Now Playing cover), Capsule for badges.

**Shadows.** `shadow(radius: 4)` grid covers, `8` detail cover, `20, y 10, black 30%` Now Playing cover.

**Layout.** Adaptive grid `min 150 max 200`, spacing 16 / row 20, horizontal padding 16; cover frame height 200 (grid), 300 (detail), 42% of height (Now Playing). Full-width filled buttons with `padding()` (16) on detail. Inset-grouped lists for Browse, Downloads, Settings.

**Now Playing background.** LinearGradient blue 30% → purple 30%, top-leading to bottom-trailing.
