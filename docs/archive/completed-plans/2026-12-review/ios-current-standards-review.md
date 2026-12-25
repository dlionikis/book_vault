# iOS code and design review plan

**Prepared:** December 23, 2026 · **Baseline:** `4003284`
**Completed December 24, 2026.** The maintainer accepted the four-tab layout and confirmed the chapter-title and badge fixes on the signed iPhone build at `92a147f`. The initial inventory and intermediate test counts below describe earlier revisions. [Phone checklist](../../../mobile/ios-phone-acceptance.md) · [Current follow-ups](../../../STATUS.md#remaining-follow-ups)

## Goal and boundaries

Produce a prioritized, evidence-backed backlog for bringing BookVault's iPhone app up to current Apple code and interface guidance. Review before choosing implementation changes. Preserve playback, offline access, saved progress, authentication, existing preferences, and released-client API compatibility.

Apple lists **iOS 27.3.1** as the current release; the installed toolchain is **Xcode 27.3 (27C47)**. Use the current SDK and runtime as the main baseline, while retaining the existing **iOS 17 minimum** unless a separate support decision justifies changing it. SDK adoption and deployment target are separate decisions. [Apple releases](https://support.apple.com/en-us/100100), [iOS 27.3 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27_3-release-notes).

Scope includes the phone app, background audio/downloads, notifications, lock-screen controls, and phone/CarPlay lifecycle interactions. The app intentionally targets iPhone only. An iPad redesign, widgets, and new Siri features are product opportunities, not prerequisites for this review.

The December 23 inventory used static inspection after CoreSimulator discovery failed. Later runtime evidence appears in the dated session results.

## Starting position

The previous [view review](../../analyses/ios-view-architecture-review.md) is historical. Its Swift 5, NavigationView, and iPad findings no longer describe the source. The [completed modernization sequence](../ios-modernization-sequencing.md) records that work.

Current source inventory, excluding generated Swift:

| Area                   | Observed state                                                                                              | Review implication                                                                                 |
| ---------------------- | ----------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| Build configuration    | Swift 6.0 language mode and complete concurrency checking on all three targets                              | Audit isolation boundaries and lifecycle behavior rather than repeat the Swift 6 migration         |
| Navigation             | No `NavigationView`; `NavigationStack` present; no `NavigationPath` or `navigationDestination` references   | Examine routing, restoration, and deep links; destination-based links are not inherently defects   |
| State                  | No `@Observable`; `ObservableObject`/`@Published` remain common                                             | Measure update fan-out before selecting an incremental Observation migration                       |
| Size                   | 87 handwritten Swift files, 20,303 lines; 57 unit/support test files and 9 UI/support test files            | Inventory counts include previews, protocols, helpers, and fixtures; they are not test-case counts |
| Large responsibilities | AudioPlayerManager 1,456 lines; DownloadManager 1,250; BookDetailView 857                                   | Trace ownership and seams; line count alone does not justify extraction                            |
| UI foundations         | System stacks, sheets, semantic fonts, palette support, mini-player hit targets, some Reduce Motion support | Preserve these strengths and verify actual behavior                                                |
| Tests                  | Player/layout/palette/offline harnesses exist                                                               | Reuse fixtures for review evidence and meaningful regressions                                      |

## Initial findings and hypotheses

These are entry points for the review, not a final severity-ranked defect list.

| ID     | Evidence in current source                                                                                                                                                                                                        | Assessment / next check                                                                                                                                                                                                                                                                         |
| ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| IOS-01 | `ContentView.swift`: seven online tabs; online/offline swaps remove multiple destinations                                                                                                                                         | Confirmed structure. Review overflow and predictability. Apple's guidance discourages overflow and disappearing tabs. Compare a smaller stable hierarchy with useful offline explanations. Existing hide-Restores behavior was intentional; any reversal requires a deliberate design decision. |
| IOS-02 | `Components/MiniPlayerInset.swift`: per-screen `safeAreaInset`; `MiniPlayerView.swift`: `.bar` background                                                                                                                         | Compare with the native tab accessory on iOS 26+, retaining a compatible older-OS path. Verify push navigation, More, keyboard, sheets, scroll edges, and expanded/inline placement. This is a modernization opportunity, not proof that current insets fail.                                   |
| IOS-03 | `Views/Player/NowPlayingView.swift`: custom `ProgressBarView` uses a drag gesture and 20-point layout height; no adjustable accessibility action                                                                                  | High-priority accessibility review. Prefer a native Slider if behavior fits, or supply adjustable semantics, spoken position/duration, and a sufficiently large hit region. Inspect VoiceOver and Voice Control behavior.                                                                       |
| IOS-04 | Same player: geometry-relative cover/spacers, title line limits, fixed transport icon sizes                                                                                                                                       | Hypothesis: small landscape windows and accessibility text may crowd controls. Validate before prescribing layout changes. Check explicit labels and hit targets for icon-only transport buttons.                                                                                               |
| IOS-05 | `Views/Search/SearchView.swift`: custom text field; full search/pagination start unretained Tasks and commit responses without query identity checks. `SearchManager.swift` cancels `suggestionDebounceTask` but never assigns it | Confirmed source gaps; reproduce stale results with delayed/out-of-order responses. Review cancellation, debouncing, page rollback, and view lifetime together. Compare `.searchable` and a native search tab with current custom behavior.                                                     |
| IOS-06 | `ThemeManager.swift`: custom mixed colors depend on appearance but do not explicitly respond to Increase Contrast                                                                                                                 | Measure all palette/surface combinations, disabled states, sheets, and system glass. Existing contrast/palette tests are useful but do not prove every rendered state passes. Absence of explicit environment handling alone is not a defect.                                                   |
| IOS-07 | `project.yml:69`: `NSAllowsArbitraryLoads: true` in shared app configuration; Release API URL uses HTTPS                                                                                                                          | Review generated and archived Release Info.plist and actual media hosts. Aim to remove broad Release exceptions while preserving narrowly scoped local development needs. Do not infer cleartext production traffic from this setting alone.                                                    |
| IOS-08 | `.github/workflows/ios-tests.yml`: lint/UI/coverage checks nonblocking; CI UI step selects login tests only                                                                                                                       | Assess which deterministic offline/player/accessibility tests can become reliable required checks. Pin a deliberate runtime/toolchain matrix; `latest-stable` alone is not reproducible.                                                                                                        |
| IOS-09 | No string catalogs in `ios/`; view strings and formatting are embedded throughout                                                                                                                                                 | Audit localizability, pluralization, spoken durations, and right-to-left layouts. Catalog adoption is an implementation option, not a requirement to translate the app immediately.                                                                                                             |

The rationale for IOS-01/02 is Apple's [tab-bar guidance](https://developer.apple.com/design/human-interface-guidelines/tab-bars) and [tabViewBottomAccessory API](<https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(content:)>), available since iOS 26. Apple recommends adopting standard controls with the latest SDK and using glass sparingly in navigation/control layers; content backgrounds should remain appropriate to content. Do not add glass to every card. [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass), [Materials](https://developer.apple.com/design/human-interface-guidelines/materials).

## Review sequence

### 1. Establish a reproducible baseline

- Record commit, toolchain, SDK, runtime, device dimensions, build configuration, and fixture/backend setup with every artifact.
- Inspect XcodeGen settings against the generated project; build Debug, Release, unit, and UI targets. Review warnings, deprecations, entitlements, privacy manifest, app icon assets, and availability guards.
- Run `npm run validate:ios`; record failing checks separately from findings introduced by review work. Use existing offline/player harnesses before requiring seeded backend flows.
- Read the [development invariants](../../../development-process.md): generated models remain generator-owned; authenticated API work continues through `APIClientProtocol`; no source audiobook modification or data reset.

**Deliverable:** baseline report with passing/failing/not-run checks and an exact reproduction route for each failure.

### 2. Review navigation and screens

Walk login/biometrics, Catalog (books/series), Browse/Recently Added, Search, Library, book details, Downloads, Restores, Settings, mini player, full player, chapters, speed, and sleep-timer sheets.

For each screen record hierarchy, primary action, typography, spacing, symbols, safe areas, keyboard behavior, scrolling, loading/empty/error/retry states, and dismissal/back behavior. Include long titles, missing artwork, archived media, unavailable cached metadata, and large libraries.

Prototype a compact navigation proposal before choosing APIs: for example Library, Discover (Catalog/Browse), Downloads, and Search, with Settings and restore status reachable within those destinations. This is a comparison candidate, not an approved redesign. Check access frequency and preserve discoverability. Evaluate typed routes only where they simplify deep links, duplicate-sheet prevention, restoration, or testing.

**Deliverable:** annotated current screenshots and a proposed screen/navigation map, with alternatives and compatibility implications. Review the existing [UI findings](../../../UI/FINDINGS.md) and screen map against rendered screens.

### 3. Review accessibility and adaptive layout

Audit essential journeys with VoiceOver and Voice Control, including seeking, play/pause, skip, chapters, downloads, and dismissal. Verify labels, traits, values, focus order, announcements, adjustable controls, and approximately 44×44-point phone touch targets. Use Dynamic Type through the largest accessibility size; adapt layout instead of shrinking essential text to fit.

Measure contrast in all four palettes, Light/Dark, and Increase Contrast. Exercise Reduce Motion, Reduce Transparency, Bold Text, and right-to-left layout. A missing custom setting handler is only actionable when the system/default behavior does not meet the requirement. [Apple accessibility guidance](https://developer.apple.com/design/human-interface-guidelines/accessibility).

Use Accessibility Inspector and focused `performAccessibilityAudit` tests for representative states, plus manual assistive-technology walkthroughs. Automated audits do not establish complete accessibility. [Apple audit guidance](https://developer.apple.com/documentation/accessibility/performing-accessibility-audits-for-your-app).

**Deliverable:** measured accessibility findings and reproducible failing journeys; identify release-blocking inaccessible core actions.

### 4. Review code, state, concurrency, and performance

- Trace ownership from `BookVaultApp` through views, protocols, and services. Audit singleton coupling, injected dependencies, view-owned models, cancellation, error propagation, and account-specific cache boundaries.
- Review Search first; then startup's sequential per-book progress requests in `ContentView`, list pagination, artwork decoding/cache eviction, file I/O, and progress persistence.
- Inspect actor crossings, lock-protected `@unchecked Sendable` types, the retroactive AVFoundation loading-request conformance, delegate callbacks, and task/observer cleanup. Compiler acceptance is evidence, not a runtime safety proof.
- Profile Release builds with Instruments: launch to usable library, first playback, scrolling, search, playback view updates, download throughput, memory, disk, and energy. Capture before/after measurements for proposed optimizations. [SwiftUI performance analysis](https://developer.apple.com/documentation/swiftui/performance-analysis).
- Consider Observation in one view-owned model only if it improves ownership or measured invalidation. Preserve protocol/mock compatibility and existing Combine integrations. Avoid app-wide rewrites and enabling new isolation defaults without measuring their consequences. [Observation migration](https://developer.apple.com/documentation/swiftui/migrating-from-the-observable-object-protocol-to-the-observable-macro), [Swift concurrency guidance](https://developer.apple.com/videos/play/wwdc2025/245/).

**Deliverable:** responsibility/dependency map, measured bottlenecks, and small independently testable refactoring proposals.

### 5. Review platform behavior and delivery

Exercise streaming versus downloaded playback, background/locked-phone playback, token expiry during playback/downloads, interruption resume policy, route changes, media-service reset handling, remote-command metadata, seek/speed persistence, end-of-book behavior, and sleep-timer boundaries.

Review background URLSession relaunch/completion handling, cancellation/resume, low storage, network changes, interrupted writes, retries, and logout/account-switch cleanup. Inspect TLS/ATS configuration, keychain access, log redaction, privacy declarations, backup exclusion, and notification permission timing. [Apple ATS guidance](https://developer.apple.com/documentation/security/preventing-insecure-network-connections).

The maintainer closed the legacy CarPlay, sleep-timer, and authenticated-playback device follow-ups on December 23, 2026. Use their archived acceptance matrices as regression scenarios when this review changes the relevant behavior; they are not outstanding delivery gates. Slow-download diagnostics and Recently Added rollout follow-ups are also closed for tracking. Inspect app-store accessibility declarations and privacy information against supported behavior if distribution uses App Store Connect.

**Deliverable:** device-verification checklist and CI changes proposed separately from product changes.

## Validation matrix

| Dimension            | Required review coverage                                                                                    |
| -------------------- | ----------------------------------------------------------------------------------------------------------- |
| OS                   | iOS 17 compatibility, iOS 26 fallback/adoption boundary, current iOS 27.3.x; record exact installed patches |
| Form factor          | Small supported phone and current large phone; portrait and supported landscape                             |
| Appearance           | All four palettes × Light/Dark on representative screens; verify System switching                           |
| Accessibility        | Default and largest text, VoiceOver, Increase Contrast, Reduce Motion/Transparency, Bold Text, RTL          |
| Connectivity/account | Online, authenticated offline, disconnect/reconnect, expired session, logout/login and account switch       |
| Media                | Streaming, downloaded, archived/restoring, missing audio/artwork, long book/title, many chapters            |
| Lifecycle            | Foreground/background, locked device, interruption, route change, app relaunch, phone/CarPlay coexistence   |

Use targeted combinations around risks, not every Cartesian combination. Simulators cover layout and deterministic fixtures; real devices cover actual audio routes, background transfers, energy, and CarPlay.

## Findings and implementation handoff

Each finding must contain: ID, severity, confidence, file/line evidence, affected OS/state, reproduction, user impact, Apple guidance or project invariant, proposed remedy, compatibility risks, effort range, and acceptance check. Label observations, reproduced defects, design recommendations, and optional opportunities distinctly.

Sequence follow-up work as: **(1)** proven correctness/accessibility/Release configuration gaps; **(2)** navigation and native mini-player/search adoption after a reviewed design; **(3)** measured service/state/performance improvements; **(4)** optional features. Keep observable behavior changes separate from large refactors. Fix tests that encode old layout assumptions only after replacing their user-facing guarantees.

The review is complete when every surface has evidence, all priority findings have concrete acceptance checks, pending physical-device checks remain explicit, and the backlog has a clear next implementation slice. Any code PR must pass the repository's required `validate:full` gate; this planning document does not claim that gate was run.

## December 24 session results

Source baseline `4003284`, Xcode 27.3 (27C47), iOS Simulator SDK 27.3. The baseline unit gate used an iPhone 18 Pro. The focused UI checks used an iPhone 17e in portrait (390 × 844 points) on iOS 27.0 (24A434), Debug, with the simulator's English locale.

The baseline `npm run validate:ios` passed with 838 unit tests, including eight skips. All four original layout cases passed across reruns. Runner termination interrupted the first attempts, and the affected case passed in isolation against the original commit. After the changes, `npm run validate:full` passed with 840 iOS unit tests, including the same eight skips. A separate `BookVault-UITests` run passed all six Now Playing cases and the Settings icon case. The broader OS matrix, including the iOS 17 minimum and the 27.3 runtime, remains open.

### IOS-03 · Now Playing seeking

**High impact, reproduced and fixed locally.** The chapter timeline could be dragged but the accessibility tree exposed no named adjustable position. The focused chapter test failed at its first element lookup on the original build. The [player](../../../../ios/BookVault/Views/Player/NowPlayingView.swift) now exposes chapter or book position, elapsed and total time in spoken units, and 30-second accessibility adjustments. The 44-point hit region retains tap and drag seeking. Chapter seeks use the chapter start offset.

The [UI checks](../../../../ios/BookVaultUITests/NowPlayingLayoutUITests.swift) found both labels and values, tapped near the upper edge of chapter two's timeline, dragged halfway through a chapterless book, and verified the resulting playhead and player layout. The harness reflects the AVPlayer completion in memory. [Unit checks](../../../../ios/BookVaultTests/Views/NowPlayingViewTests.swift) exercise adjustment directions, boundaries, and unknown duration. A physical-device VoiceOver and Voice Control walkthrough with real playback remains open.

### BookVault app icon

The [hardcover artwork](../../../design/app-icon/bookvault-concept.svg) borrows Session Scribe's layered ivory and colored surfaces. The [generator](../../../../ios/scripts/generate-app-icons.swift) renders eight opaque 1024-pixel icons and matching Settings thumbnails. The built app registers the primary icon and all seven existing alternate names. The [Settings UI check](../../../../ios/BookVaultUITests/PaletteUITests.swift) found eight hittable choices and identified the saved Purple selection. Its result bundle includes the rendered picker.

### IOS-05 · Stale search results

**Medium severity, high confidence, reproduced in both paths.** With the Search field reading `newer` and its matching result visible, a late response to `older` replaced the result. Releasing page two of `paged` similarly restored the first query's combined pages. A reader can open a book that belongs to the previous query. Both cases exercised the real [search view](../../../../ios/BookVault/Views/Search/SearchView.swift) and networking on loopback.

To replay, start the [fixture](../../../../ios/scripts/fixtures/search-race.py) with Python 3. Build Debug with `API_BASE_URL=http://127.0.0.1:48716`, launch on a simulator with `--uitesting --harness-library`, and open Catalog → Search catalog. Submit `older` and wait for the fixture to print that page one is held. Clear the field, submit `newer`, and wait for “Newer result 1”. Run `curl -X POST http://127.0.0.1:48716/release/older`. Repeat with `paged`, wait for page two to be held, and release `/release/paged`. Restart the fixture and relaunch the app to reset the gates and search cache.

**Implemented locally.** The [search session](../../../../ios/BookVault/Views/Search/SearchSession.swift) gives each submission and page request a unique identity. Editing or clearing the field invalidates its pending work immediately. Suggestions wait for 300 ms of inactivity and a two-character trimmed query. A failed page keeps the existing books visible and offers a retry for the same page. The [state tests](../../../../ios/BookVaultTests/Views/SearchSessionTests.swift) deliver obsolete successes and errors directly, including a repeated submission with identical text.

The [simulator regression tests](../../../../ios/BookVaultUITests/SearchResponseOrderUITests.swift) cover the two response-order cases, clearing a pending search, a page-two failure followed by a successful retry, and autocomplete handing off to submitted results. All five cases passed on the iPhone 17e simulator across runs. The test runner was terminated during one clear-field case, which passed on its isolated rerun. The full validation gate passed with 844 iOS unit tests and eight skips. Start a fresh fixture for each suite run. Replace the simulator ID below with an available iPhone.

```bash
# Terminal 1, from the repository root
python3 ios/scripts/fixtures/search-race.py

# Terminal 2, from the repository root
cd ios
TEST_RUNNER_BOOKVAULT_SEARCH_FIXTURE=1 xcodebuild test \
  -scheme BookVault-UITests -destination "platform=iOS Simulator,id=$IOS_SIMULATOR_ID" \
  -parallel-testing-enabled NO -only-testing:BookVaultUITests/SearchResponseOrderUITests \
  API_BASE_URL=http://127.0.0.1:48716
```

### IOS-07 · Release transport security

**Release configuration gap confirmed and corrected locally.** The first signed December 24 search build had a Boolean `NSAllowsArbitraryLoads` set to true despite having an HTTPS API base URL. The updated [XcodeGen specification](../../../../ios/project.yml) uses the system ATS defaults for Release and builds a Debug plist with `NSAllowsLocalNetworking` for local HTTP development. Both configurations inherit the same phone and CarPlay scene definitions.

- **Signed artifacts.** The updated production archive and exported ad hoc IPA both contained `APIBaseURL=https://bookvault.lionikis.com` and no `NSAppTransportSecurity` dictionary. The extracted app passed strict code-signature verification. To repeat, run `npm run ios:adhoc` and inspect `Info.plist` in both `Products/Applications/BookVault.app` in the archive and `Payload/BookVault.app` in the IPA.
- **Production hosts.** Both ECS services referenced task definition `book-vault:9` in `us-east-1`. The [stream route](../../../../app/api/books/%5Bid%5D/stream/route.ts), [download route](../../../../app/api/downloads/%5BbookId%5D/route.ts), and [cover helper](../../../../lib/media.ts) use S3 presigning in production. The API health endpoint returned HTTP 200 over HTTPS. Signed HEAD requests for an audio object and a cover on `book-vault-media.s3.us-east-1.amazonaws.com` also returned 200.
- **Debug compatibility.** The built Debug app contained only the local-networking ATS exception. On the iPhone 17e simulator, the search UI test received suggestions and full results over HTTP from the loopback fixture.
- **Phone acceptance.** The maintainer reported the updated ad hoc build verified after the search, cover, streaming, seek, download, and offline-playback checklist on December 24. This is maintainer-reported acceptance of IOS-07. The separate assistive-technology walkthrough under IOS-03 remains open.

### IOS-01 · Navigation overflow

**Reproduced on iPhone 17e, iOS 27.0 (24A434), portrait.** The December 24 Debug library fixture used a cached book and mini-player. Online and offline describe the fixture’s connectivity state. Browse shows its network error because the fixture had no catalog backend.

![Current online Browse tab bar, the system More list, and offline Downloads](../../../design/ios-navigation/current-navigation.png)

The simulator showed Catalog, Browse, Search, Library, and More online. More contained Downloads, Restores, and Settings. Opening More made the mini-player unavailable on that list. After opening Restores and disconnecting, the visible tabs became Offline, Library, Downloads, and Settings. Downloads opened the local list and the mini-player was visible. Reconnecting restored More. This confirms a discoverability and player-access problem on the online overflow screen. The capture did not exercise physical audio interruptions.

**Four-tab navigation.** The [interactive route prototype](../../../design/ios-navigation/proposal.html) lets a reviewer switch connectivity, follow secondary routes, and return to a tab. It models navigation only. The maintainer selected My Library as the default launch screen. The app now opens the existing Library tab on an ordinary authenticated cold launch, both online and offline. The session branch implements the four-tab layout for phone testing.

| Tab       | Online                                                | Offline                                                           |
| --------- | ----------------------------------------------------- | ----------------------------------------------------------------- |
| Catalog   | Books, Series, Search and discovery shortcuts         | In-content offline explanation with retry and a link to Downloads |
| Library   | My Library and its Books/Series modes                 | Cached library metadata and downloaded playback                   |
| Downloads | Local downloads, transfer status and Restore Requests | Local downloads                                                   |
| Settings  | Appearance, playback, storage and account preferences | Settings available on the same tab                                |

The maintainer chose direct access to Settings after phone testing. Search is available from Catalog in both Books and Series mode. An empty search offers Recently Added, Authors, Narrators, and Categories. Back returns to the reader’s place in Catalog.

**Navigation acceptance checks**

- Keep all four tab labels and positions stable across disconnect and reconnect. Verify that a fresh launch selects Library online and shows the cached Library offline. A reconnect keeps the reader on their chosen tab. Retain the current retry action on network-only screens.
- Keep one navigation stack per tab. Preserve Books/Series choices and the user's Search query when visiting another tab. When connectivity drops, cancel pending catalog/search work. Resume from the active screen after reconnecting.
- Keep the mini-player accessible on each root and on Recently Added, Settings, and Restore Requests, with one inset per visible screen. Opening a book from a restore notification or the player should present one detail sheet and return the reader to their prior location.
- Verify on the iOS 17 deployment target and the current runtime with default and accessibility text sizes. Update tab and offline UI tests to assert access to each destination and playable downloads. Keep the native mini-player accessory evaluation (IOS-02) as its own change.

Downloads opens Restore Requests. Catalog and its Search destination display the offline explanation in place. Retry checks connectivity on the current tab. Search keeps its query through a disconnect. The screenshot above records the previous navigation.

### IOS-05 · Search entry and keyboard

The December phone test established Catalog as the entry point for both Books and Series. The search screen owns its field, clear action, suggestions, submitted pages and connectivity transitions. A native search tab would change that tested hierarchy. A navigation-bar searchable field would move the field and its focus/clear behavior; the response-order fix works independently of that control. Retain the current visible field and the tested Back behavior.

### IOS-07 · Privacy, diagnostics and device backups

The app now reports HTTP status and endpoint paths without dumping login/refresh responses or signed media URLs. The packaged privacy manifest declares account and device identifiers and listening interactions used for app functionality. Download requests use the vendor identifier, and authorized restore notifications register a device token. The web privacy page describes both. Sign-in credentials use the device-only Keychain after first unlock; the biometric item requires unlock. Notification authorization is requested after authentication. Download and artwork directories are excluded from device backups, including on upgrade; unsynced listening progress uses a separate location.

### IOS-08 · Test matrix

The iOS workflow pins runner, toolchain, phone and runtime. It exercises sign-in, accessible chapter seeking and offline navigation at larger text sizes on an iPhone SE (3rd generation) with iOS 18.5 and an iPhone 17 with iOS 26.5. Strict lint, unit tests and a 22% app-target line coverage floor run on the newer lane. The baseline app coverage was 23.77%. The API workflow checks generated Swift drift. [Hosted runner inventory](https://github.com/actions/runner-images/tree/main/images/macos) · [iOS workflow](../../../../.github/workflows/ios-tests.yml)

The local Xcode 27.3 installation includes iOS 26.2, 26.4.1, 26.5 and 27.0 simulators. iOS 17 remains the deployment minimum. Its device runtime and physical audio, biometric and accessibility behavior require separate acceptance. [Phone checklist](../../../mobile/ios-phone-acceptance.md)

### Player, accessibility and lifecycle results

- IOS-02 and B-12 use the native tab accessory on iOS 27 and later, with the existing inset on earlier versions. Readers can hide it without stopping audio and restore it in Settings. [Interaction measurements and compatibility checks](ios-mini-player-review-results.md)
- IOS-03, IOS-04, IOS-06 and IOS-09 cover reachable controls at the largest text size, landscape, seek direction in RTL, palette contrast and localized book counts and time formatting. The player chapter label measured at least 5.59:1 across the 16 tested combinations. [Accessibility measurements](ios-accessibility-review-results.md)
- The 100-book cold progress lookup went from 101 requests to one with the new server response. The app retains older-server support. Playback and offline fixes cover stale callbacks, paused handoff, failed transfers and timestamped progress replay. [Performance and lifecycle evidence](ios-performance-lifecycle-results.md)
- Failed restores remain visible for retry. A failed-only list stops polling. Pull-to-refresh, timer and initial loads share a guard against overlapping requests. [Restore list tests](../../../../ios/BookVaultTests/Services/RestoreRequestsViewModelTests.swift)

The CI matrix was published in [PR #173](https://github.com/dlionikis/book_vault/pull/173). The signed phone build can be tested independently.

### Integrated validation

The final `npm run validate:full` on the chapter-title change passed formatting, lint, type checking, generated-model checks, 600 default Jest cases, 48 database integration cases, 295 contract-mode cases, Chromium smoke and 857 iOS unit cases with eight skips and zero failures. All 11 Now Playing layout UI tests passed separately. Earlier integrated runs measured 24.46% BookVault.app unit line coverage and passed WebKit smoke.

Five focused UI cases passed together on iPhone 18 Pro Max, iOS 27.0: chapter seeking, the largest-text speed sheet, cached playback after offline launch, hiding/restoring the mini-player, and keeping the search query across connectivity changes. A separate XCTest accessibility audit passed element detection, trait and description checks on the rendered full player. The iOS 26.5 simulator built the app but stalled launching the test runner on this Mac on two attempts. The iOS 26.2 comparison reproduced a native title gesture failure. The production inset passed the hide/restore and cached-detail journeys on that runtime. A physical iOS 17 result is still needed.
