# Project Status & Roadmap

Updated December 24, 2026.

---

## Current State

**Production**: https://bookvault.lionikis.com

The December iOS review and documentation audit are complete on the PR branch. The maintainer tested the signed ad-hoc build at `92a147f` on an iPhone and confirmed both the chapter titles and Home Screen badge clearing. [PR #173](https://github.com/dlionikis/book_vault/pull/173)

| Area                       | Completed in this review                                                                                                                                                                                                                                 |
| -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| iPhone navigation          | Signed-in launch opens My Library. Catalog, Library, Downloads and Settings use compact titles. Catalog and Library share a full-width Books/Series control. Catalog contains search and discovery.                                                      |
| Playback and offline       | The mini-player stays reachable across navigation and can be hidden or restored in Settings. The full player supports large text, landscape and adjustable seeking. Offline playback, download handoff and progress replay received regression coverage. |
| Chapters and notifications | Existing books show their source chapter titles. Future imports keep the title separate from track order and use “Track N” for unnamed tracks. Opening BookVault clears the restore badge, including offline.                                            |
| Web and backend            | Catalog sorting applies across pages. Authenticated artwork, contrast and keyboard focus were corrected. Protected bearer routes check for a current account. Series additions handle concurrent requests.                                               |
| Validation                 | The final local gate passed 600 default Jest cases, 48 database integration cases, 295 contract-mode cases, Chromium smoke and the iOS unit suite (857 cases, eight skips). All 11 focused Now Playing UI cases passed separately.                       |

The Release app used the existing production service during phone testing. The single-request last-played lookup requires the server change in the PR. [Review results](archive/completed-plans/2026-12-review/ios-current-standards-review.md) · [Audit dispositions](archive/completed-plans/2026-12-review/documentation-audit-2026-12.md)

---

## July 2026 merge history

| PR       | Description                                                                   | Date   |
| -------- | ----------------------------------------------------------------------------- | ------ |
| #145–148 | **CarPlay**: chapter loading in the player, scene + templates, Now Playing    | Jul 31 |
| #144     | iOS Swift 6 language mode + strict concurrency; next/next-auth patches        | Jul 31 |
| #141–143 | iOS audio-interruption resume; audio-session category fix (iOS 26)            | Jul 30 |
| #140     | iOS mini player moved to a full-width bottom bar                              | Jul 30 |
| #137–139 | iOS XCUITest target, login + critical-path smoke flows, hit-test fix          | Jul 30 |
| #133–136 | iOS modernization: singleton observation, Sendable, NavigationStack, #Preview | Jul 30 |
| #131–132 | Shared token-refresh coordinator (~2h logout fix); offline login mode         | Jul 28 |
| #123–130 | Series View Toggle: Books/Series toggle on Catalog + Library (web + iOS)      | Jul 26 |
| #119–122 | Admin infra health checks, Restores tab, ECS running tasks                    | Jul 25 |
| #87      | iOS Phase 6: Playwright web smoke (E2E)                                       | Jul 17 |
| #86      | iOS Phase 5: AuthenticatedResourceLoader + tests                              | Jul 17 |
| #83–85   | iOS test coverage: SystemKeychain, `/api/audio`, CoverCacheManager            | Jul 16 |
| #79      | Pre-restore hardening P0+P1 (PRs #76–#78 landed)                              | Jul 14 |
| #75      | Security P0: auth on images route, admin-gate chapters                        | Jul 12 |
| #72      | Admin dashboard with AWS monitoring                                           | Jul 8  |

---

## Roadmap

### Remaining follow-ups

- Record device-specific coverage for iOS 17, spoken VoiceOver and Voice Control, physical audio routes and background transfer relaunch. Release launch-time and energy measurements also need hardware. The checklist is reusable for future builds. [Phone acceptance checklist](mobile/ios-phone-acceptance.md)
- Desktop Safari rendering and screen-reader announcements remain open web checks. [Web UI findings](UI/FINDINGS.md)
- Revisit deferred dependency upgrades when their compatibility conditions change. Keep the legacy `audioUrl` response until installed-client evidence supports its removal. [Dependency watch list](plans/dependency-deferrals.md) · [Backend decisions](archive/completed-plans/2026-12-review/backend-audit-results.md)

### Completed features and closed follow-ups

Closed for tracking per maintainer direction, December 23, 2026:

- [x] Slow-download diagnostics ([archived investigation](archive/analyses/download-diagnostics.md)).
- [x] CarPlay verification ([archived implementation](archive/ios-phases/carplay-implementation-plan.md)).
- [x] Sleep-timer and authenticated-playback device checks ([sleep timer](archive/ios-phases/sleep-timer-plan.md), [testing hardening](archive/completed-plans/testing-hardening-implementation.md)).
- [x] Recently Added implementation and rollout ([archived record](archive/completed-plans/ios-browse-recently-added.md)).
- [x] Sleep timer, whole-book remaining time, volume-slider removal, and biometric login.
- [x] Additional palettes, offline Restores visibility, and offline Now Playing book details ([completed tasks](tasks/README.md)).
- [x] Swift 6/strict concurrency, NavigationStack modernization, mini-player bottom bar, shared token refresh, and offline login.
- [x] S3 archive restore, series view toggle, pre-restore hardening, and dependency major-upgrade ladder. [Implementation history](archive/completed-plans/README.md).

These closure decisions preserve the original test/deployment history; no new runtime validation was performed during documentation cleanup.

### Future Ideas

- **User Lists** - Custom collections ("Favorites", "Want to Listen", etc.)
- **Enhanced Search** - Filters, advanced syntax, saved searches
- **Analytics** - Listening stats, most played, streaks

---

## Completed Milestones

### December 2025 - January 2026

- ✅ AWS deployment (ECS, RDS, S3, SSL, custom domain)
- ✅ iOS app (all 8 phases + background downloads)
- ✅ OpenAPI contract tests (100% coverage)
- ✅ Presigned S3 URLs
- ✅ Code quality (SwiftLint, lint-staged)

### Earlier (December 2025)

- ✅ Web app (browse, search, playback, auth, dark mode)
- ✅ Storybook integration
- ✅ Mobile API backend (S3 streaming, range requests)

---

## Quick Commands

```bash
# Development
docker-compose up -d && npm run dev

# Testing
npm test                    # Unit tests only
npm run test:contract       # API contract tests
npm run validate:full       # Complete repository gate

# iOS
npm run api:generate:swift  # Regenerate Swift models
cd ios && xcodegen generate # Rebuild Xcode project
```

**Default credentials**: testuser / password123

---

## Links

| What            | Where                                                      |
| --------------- | ---------------------------------------------------------- |
| AWS Deployment  | [aws-deployment-reference.md](aws-deployment-reference.md) |
| iOS Maintenance | [mobile/architecture.md](mobile/architecture.md)           |
| API Reference   | [api/openapi.yaml](api/openapi.yaml)                       |
| Architecture    | [architecture.md](architecture.md)                         |
