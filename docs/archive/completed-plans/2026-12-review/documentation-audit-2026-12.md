# Documentation plans and audits: disposition review

**Reviewed:** December 23, 2026 · **Source baseline:** `4003284`
**Completed December 24, 2026.** The December 23 baseline below records the original findings. The [December 24 dispositions](#december-24-disposition) record the implementation decisions. The maintainer verified both subsequent phone fixes on signed build `92a147f`. [Current follow-ups](../../../STATUS.md#remaining-follow-ups)

## What this review establishes

Reviewed the active plan/task/audit documents, documentation index and status page, archive summaries, and unfinished archive checklists. Cross-checked material open/completed claims against owning code, configuration, and existing tests. This is not a new comprehensive backend security audit or a claim that historical test results still pass.

The main problem is contradictory status: old reviews describe already-fixed issues, the roadmap omits newer completed features, and archived documents still contain real follow-ups. Keep one current backlog and retain old documents as dated evidence. An unchecked historical checkbox is not proof that code is missing; an archive location is not proof that every acceptance check passed.

Ten completed/superseded documents have been moved into the archive. Historical results retain their dates; maintainer-directed closure is recorded separately from newly executed validation.

## Archived documents

| Record                                                                              | Disposition                                                          |
| ----------------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| [iOS view review](../../analyses/ios-view-architecture-review.md)                   | Superseded by the current iOS standards review                       |
| [Authentication incident](../../analyses/ios-authentication-analysis.md)            | Resolved incident; shared refresh coordination is implemented        |
| [Playback architecture snapshot](../../analyses/ios-audio-playback-architecture.md) | Historical; predates current CarPlay, sleep timer, and player UI     |
| [July architecture/test audit](../../analyses/architecture-review-2026-07.md)       | Superseded; remaining actionable items reconciled below              |
| [OpenAPI manual edge cases](../../analyses/phase-4-manual-edge-cases.md)            | Dated completed validation record                                    |
| [Color themes](../ios-additional-color-themes.md)                                   | Implemented; historical validation preserved                         |
| [Recently Added](../ios-browse-recently-added.md)                                   | Implementation and rollout follow-up closed per maintainer direction |
| [Hide Restores offline](../ios-hide-restores-offline.md)                            | Implemented; future navigation redesign is a separate decision       |
| [Offline player-to-detail navigation](../ios-offline-now-playing-book-details.md)   | Implemented; historical validation preserved                         |

[Archive index](../../README.md) records locations and closure conventions. All inbound/outbound Markdown links were reconciled; unavailable historical documents are named as text instead of dead links.

## December 23 baseline for maintained references

| Document / group                                                                                                          | Action                                                                                                                                                                                                                                                                                                             |
| ------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| [Current iOS review plan](ios-current-standards-review.md)                                                                | Primary review workstream. Includes code/design criteria, initial findings, runtime matrix, and completion criteria.                                                                                                                                                                                               |
| [Dependency deferrals](../../../plans/dependency-deferrals.md)                                                            | Keep as a watch list, not an implementation promise. Refresh dated upstream blockers before scheduling majors. Check installed lockfile and scoped Effect override before removal. No current npm security result was collected in this review.                                                                    |
| [Audible automation proposal](../../../plans/audible-download-plan.md)                                                    | Keep as explicitly unstarted/deferred product proposal. No corresponding download automation script was found; existing Libation import scripts are a different workflow. Confirm continuing product interest before creating implementation work. Fix its relative links if retained.                             |
| [UI reconstruction findings](../../../UI/FINDINGS.md), [screen map](../../../UI/SCREEN_MAP.md), tokens and flow artifacts | Keep active as source-derived design reference. Reconcile against live screens before treating every observation as a defect. Existing tab overflow, downloaded-cover placeholder, and page-local web sorting are supported by source. Cross-platform differences need product judgment, not automatic uniformity. |
| [Mobile architecture](../../../mobile/architecture.md)                                                                    | Rewrite as current maintained reference. Its App/Features/Networking tree is not the actual flat Services/Views tree. Document real ownership, protocols, shared refresh, background downloads, offline caches, multi-scene CarPlay, and navigation.                                                               |
| Mobile setup/features/API examples                                                                                        | Keep; verify examples/toolchain against `project.yml`, `APIClientProtocol`, release scripts, and actual paths while refreshing architecture. Do not archive useful setup/runbook material just because it is old.                                                                                                  |
| [Development process](../../../development-process.md), testing, security/config/import/deployment runbooks               | Keep as maintained operational references. Preserve hardening invariants and validation commands. Generated infrastructure inventory and live AWS state are not verified here.                                                                                                                                     |
| [Index](../../../INDEX.md), [status](../../../STATUS.md), [code map](../../../code-map.md)                                | Refresh navigation and remove contradictory current-state claims. Keep historical merge tables explicitly dated. Repair the link issues below.                                                                                                                                                                     |

## December 23 reconciliation of the July architecture audit

| Finding                                  | Current source evidence                                                                                                | Decision                                                                                                                                                                         |
| ---------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| SEC-2: bearer access after user deletion | `lib/auth.ts:getAuthUserFromRequest` returns verified token identity without fetching the user                         | Still open policy/correctness decision. Add parity with web revocation or explicitly document accepted token-lifetime semantics. This review did not test production revocation. |
| SEC-4: shell ffprobe/no timeout          | `lib/audio-metadata.ts` uses `execFile` argument arrays and `FFPROBE_TIMEOUT_MS = 30_000` in both extraction functions | Resolved in source; remove from active backlog.                                                                                                                                  |
| D-2: chapter POST leaks exception text   | Chapter route logs internally and returns fixed `Failed to re-extract chapters` response                               | Specific leak resolved. A shared error-response helper remains optional cleanup.                                                                                                 |
| D-3: entity-detail limit uncapped        | `lib/api-helpers.ts` delegates to capped `parsePagination`                                                             | Resolved. Do not conflate with page-local frontend sorting below.                                                                                                                |
| D-4: per-process limiter/cache           | `lib/rate-limit.ts` now explicitly documents per-ECS-task/reset semantics; `admin-cache.ts` remains an in-memory Map   | Documentation part improved. Decide whether stronger shared enforcement/cache consistency is needed; source review cannot establish current ECS topology.                        |
| D-5: absent boundaries/player dark mode  | `app/error.tsx`, `loading.tsx`, `not-found.tsx` exist; `components/AudioPlayer.tsx` has dark variants                  | Specific missing-boundary/player-style work resolved. Separate UI findings still identify other components needing dark-mode review.                                             |
| D-6: refresh check-then-act race         | `TokenRefreshCoordinator` coordinates API and playback paths; focused concurrency tests exist                          | Prior race fix implemented. Preserve regression coverage; no repeat migration. Large service responsibilities remain review candidates, not proven bugs.                         |
| Orphan Prisma mock                       | `__mocks__/@/lib/prisma.ts` no longer exists                                                                           | Resolved.                                                                                                                                                                        |
| Series-add N+1 loop                      | `app/api/library/series/[seriesId]/route.ts` still loops through `findUnique`/`create`                                 | Remaining efficiency/concurrency opportunity. Require behavior tests and a demonstrated reason before prioritizing.                                                              |
| Low-value AudioPlayer tests              | `__tests__/components/AudioPlayer.test.tsx` includes rendered UI and interaction assertions                            | Old blanket deletion recommendation is not current evidence. Assess remaining cases individually.                                                                                |
| Missing default rate-limit tests         | `__tests__/lib/rate-limit.test.ts` exists                                                                              | Test-file absence resolved; execution/result not rechecked.                                                                                                                      |
| Prisma 6→7 pending                       | `package.json` pins client/CLI/adapter to Prisma 7.10.1                                                                | Implemented. The deferral list remains separate.                                                                                                                                 |

## December 24 disposition

| IDs        | Result                                                                                                                                                                    | Evidence                                                                                                       |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| B-01, B-12 | Phone navigation, player behavior, accessibility, performance, delivery and device acceptance are tracked together in the iOS review.                                     | [Review results](ios-current-standards-review.md) · [Phone checklist](../../../mobile/ios-phone-acceptance.md) |
| B-04       | Protected bearer routes require a current account. Mobile verification reports an invalid token after account deletion.                                                   | [Backend audit and regression tests](backend-audit-results.md)                                                 |
| B-05       | Retain per-task progress throttling and admin snapshots. The read-only ECS check observed two running Spot tasks.                                                         | [Topology and consistency decision](backend-audit-results.md#b-05--per-task-state)                             |
| B-06       | Web catalog sorts before pagination. Web contrast, focus and loading states improved. Downloaded phone rows use cached artwork.                                           | [Rendered web findings and artwork checks](../../../UI/FINDINGS.md)                                            |
| B-07       | Bulk series additions serialize concurrent library creation and skip existing memberships. Restore failures keep exception details in server logs.                        | [Backend audit](backend-audit-results.md)                                                                      |
| B-08       | Targeted dependency updates cleared the production npm audit. Major upgrades have explicit compatibility triggers.                                                        | [Dependency deferrals](../../../plans/dependency-deferrals.md)                                                 |
| B-11       | Keep the legacy audioUrl field for installed clients. Its removal depends on installed-client compatibility evidence.                                                     | [Legacy playback decision](backend-audit-results.md#b-11--s3-legacy-playback)                                  |
| B-13       | Replaced the fictional mobile source tree and API examples, refreshed the setup and distribution commands, and distinguished the old UI drawings from current navigation. | [Mobile reference index](../../../mobile/README.md)                                                            |

**Already implemented, remove from active feature backlog:** volume-slider removal; whole-book remaining time; duration/end-of-chapter sleep timer with fade behavior; Face ID/Touch ID login; Swift 6/strict concurrency; NavigationStack migration; the four recent iOS task implementations. Feature implementation is confirmed in source; associated legacy diagnostics/rollout/device follow-ups are closed per maintainer direction below.

### December 24 phone reports

- **B-15 · Chapter numbering.** The ten latest production uploads contained 565 track rows. Of those, 408 had an explicit chapter number in the title that differed from the stored track position. Eight books were affected. Opening credits, recaps, part headings and the decimal chapter 9.5 in _Spell Weaver 3_ explain why the offset varies. The player and chapter list now use source titles. The importer keeps the one-based position for ordering and uses “Track N” for missing names. Existing titles work directly from the API or local cache. [Import behavior](../../../importing-audiobooks.md) · [Phone check](../../../mobile/ios-phone-acceptance.md)
- **B-16 · Home Screen badge.** Fixed in the iOS app. A background restore notification sets the badge to 1. Activating BookVault clears it locally. Foreground restores can still show a banner and play a sound. On the iPhone 17e simulator, the badge cleared on an offline cold launch and on resume after a background notification. It stayed at zero when a notification arrived in the foreground. [Phone acceptance](../../../mobile/ios-phone-acceptance.md)

## Closed follow-ups — December 23, 2026

These items are treated as complete for project tracking at the maintainer's direction. This cleanup does not claim new device logs, deployment records, or a diagnosed download root cause.

| ID   | Closed item                              | Historical record                                                                               |
| ---- | ---------------------------------------- | ----------------------------------------------------------------------------------------------- |
| B-02 | Slow-download diagnostic investigation   | [Capture procedure and observations](../../analyses/download-diagnostics.md)                    |
| B-03 | Recently Added rollout verification      | [Completed feature/rollout record](../ios-browse-recently-added.md)                             |
| B-09 | CarPlay verification follow-up           | [CarPlay implementation and acceptance matrix](../../ios-phases/carplay-implementation-plan.md) |
| B-10 | Authenticated-playback real-device check | [Testing hardening Phase 5](../testing-hardening-implementation.md)                             |
| B-14 | Sleep-timer device check                 | [Sleep-timer implementation](../../ios-phases/sleep-timer-plan.md)                              |

Sleep timer, whole-book remaining time, volume-slider removal, and biometric login are completed features. They remain regression-test surfaces for future changes, not unfinished delivery tasks.

## Historical checklists and retained deferrals

- **CarPlay, sleep timer, and testing hardening:** their current archive headers record maintainer closure. Older pending statements/checklists are retained as historical snapshots, not outstanding work.
- **S3 restore v2:** retain the legacy-client `audioUrl` compatibility deferral (B-11). Other old unchecked infrastructure lines conflict with the completion narrative; do not recreate infrastructure from historical checklists.
- **App Store submission guide:** remains historical. Current signing/privacy review is part of the iOS standards review, not an instruction to repeat old setup.
- **Other completed archives:** unchecked plan templates do not automatically reopen work. Optional CloudFront/billing ideas remain optional unless explicitly scheduled.

## Link and navigation hygiene

The archive cleanup repaired inherited relative-path errors as well as links affected by the ten moves, including source paths with encoded route segments. References to historical documents no longer present in the repository are now explicit plain-text citations. The code map points to current browse/progress components and the test-only Zod schema location; mobile onboarding points to current maintained references.

Generated API HTML and infrastructure inventory remain generated artifacts rather than tracked source requirements. Code samples and historical test narratives are preserved. The local-link check covers non-fenced Markdown file targets; it does not certify external URLs or historical source line anchors.

The December 24 disposition above records the mobile documentation refresh.
