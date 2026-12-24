# Project Status & Roadmap

**Last Updated**: December 23, 2026 _(documentation/source reconciliation; Recent Merges remains a July 2026 historical snapshot)_

---

## Current State

**Production**: https://bookvault.lionikis.com

| Platform    | Status                                                        |
| ----------- | ------------------------------------------------------------- |
| Web App     | ✅ Complete - Browse, search, playback, progress, dark mode   |
| iOS App     | ✅ Complete - All 8 phases + background downloads             |
| Backend API | ✅ Complete - OpenAPI spec, contract tests, dual auth         |
| AWS         | ✅ Live - ECS Fargate, RDS PostgreSQL, S3 (514 GB, 691 books) |

**Current review and remaining work**: See the [documentation audit](plans/documentation-audit-2026-12.md) for the active backlog and completed archive cleanup. Next work is the [iOS code/design review](plans/ios-current-standards-review.md), deleted-user bearer access semantics, shared-state expectations, remaining web UI findings, dependency deferrals, conditional S3 legacy-client cleanup, mini-player dismissal, and maintained architecture documentation. Diagnostics, CarPlay verification, sleep-timer/authenticated-playback device checks, and Recently Added rollout follow-ups are closed per maintainer direction on December 23, 2026.

**Verification boundary**: This refresh reviewed repository source and existing validation records; it did not verify live AWS inventory, current production deployment, installed iOS builds, or physical-device acceptance. The platform table above summarizes project capabilities, not a new production health check.

---

## Recent Merges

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

### Next Up

- [ ] Execute the [current iOS code/design review](plans/ios-current-standards-review.md).
- [ ] Address remaining backend/web/dependency decisions in the [reconciled backlog](plans/documentation-audit-2026-12.md#work-that-must-remain-visible).
- [ ] Define and implement mini-player dismissal behavior.
- [ ] Refresh maintained mobile architecture and source examples.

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
