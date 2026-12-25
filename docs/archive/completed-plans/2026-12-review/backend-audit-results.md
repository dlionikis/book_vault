# Backend audit results

December 24, 2026. Source review started at `a8102fe`. The ECS observation used a read-only service description. Database tests used an isolated local PostgreSQL instance.

## B-04 · Deleted accounts

Protected user routes already performed a primary-key existence check after decoding a mobile token. The gap was mobile verification, which returned success based on the token alone. The admin guard rejected a deleted account as a non-admin.

The mobile verifier, user guard and admin guard now resolve the same signed identity to a current account with one database lookup per bearer request. After a committed deletion, the next protected request receives 401, including admin requests. The verification endpoint retains its HTTP 200 contract and returns `{ valid: false, user: null }`. An existing non-admin account receives 403 on admin routes. Web sessions have their own account and role lookup in the NextAuth JWT callback. Refresh tokens reference the account with cascading deletion. Previously issued S3 URLs retain their own expiry.

A PostgreSQL integration test issues a valid token to a fixture admin, exercises all three paths, deletes the account, then checks those paths again with the same token. [Authentication invariant](../../../development-process.md#51-auth-on-every-route-p0-1-p1-1) · [Functional test](../../../../__tests__/integration/deleted-account.test.ts)

## B-05 · Per-task state

`aws ecs describe-services` returned the following counts for cluster `book-vault` in `us-east-1` on December 24. Both services reported ACTIVE with one deployment.

| Service             | Capacity provider | Desired | Running | Pending |
| ------------------- | ----------------- | ------: | ------: | ------: |
| book-vault-spot     | FARGATE_SPOT      |       2 |       2 |       0 |
| book-vault-fallback | FARGATE           |       0 |       0 |       0 |

Retain per-task state for these two uses.

- **Progress writes.** Single and batch progress requests share a 100-request, 60-second, fixed-window bucket per account per task. The goal is to moderate repetitive saves. Two tasks can each accept 100 requests in their respective windows. Replacement tasks start with empty counters. A strict service-wide quota would require shared enforcement. Login and refresh also use task-local buckets with separate namespaces. Download accounting uses database rows. [Limiter](../../../../lib/rate-limit.ts)
- **Admin dashboard reads.** Every cache consumer calls `requireAdmin` before reading the map. A cold task fetches its own copy. Requests can see snapshots of different ages, bounded by each entry's TTL. Health and restores use one minute, ECS health five minutes, budgets and storage one hour, costs 24 hours. These are display snapshots, so independent expiry and duplicate upstream reads are acceptable. Revisit if duplicate upstream queries consume a service quota or an operation requires coherent invalidation. [Cache implementation](../../../../lib/admin-cache.ts)

## B-07 · Series adds and error responses

For N visible books the old route made N membership lookups and up to N separate inserts. Its existence check and insert could race. Two first adds could also create separate personal lists because list names allow duplicates. The shared single-book and series writers now acquire a per-account row lock inside a PostgreSQL transaction, resolve or create the personal list, and submit one Prisma bulk insert with `skipDuplicates`. The membership uniqueness constraint determines the number added. Failures roll back creation and insertion together. Legacy lists keep their existing names and identities.

The series route still filters hidden titles before adding, reports the visible count as `total`, and returns 404 for an empty or entirely hidden series. The integration test races two first-time series adds with a single-book add, checks aggregate counts, retries, and inspects the stored memberships and list count. [Library writer](../../../../lib/personal-library.ts) · [Concurrency and visibility test](../../../../__tests__/integration/library-series-add.test.ts)

Chapter extraction and the series membership handlers already log exceptions internally and return fixed error strings. Series restore still echoed an exception in a failed per-book result. It now returns a fixed message while logging the book, series and exception. The test checks that another book in the same request can succeed. Keep the route-specific status codes and messages. A general error wrapper offered no additional behavior for these paths. [Restore route test](../../../../__tests__/api/series/restore-route.test.ts)

## B-08 · Dependencies

The December 24 production audit fell from three high and three moderate package findings to zero after targeted lockfile updates and a Prisma-version-scoped MySQL2 override. The installed Prisma config still pins an affected Effect version, so its existing override remains necessary. The watch list records the published peer ranges, override removal conditions and independent Tailwind visual migration. [Dependency deferrals and upstream sources](../../../plans/dependency-deferrals.md)

## B-11 · S3 legacy playback

Keep returning `audioUrl` from the book transformer. With audio present this resolves to the presigned URL in S3 mode or the local audio route in development. An older installed client can still depend on that field. Removing it requires evidence that all supported installed clients use the stream endpoint. The transformer suite asserts the populated field, and the stream route suite checks local and S3 responses. Installed-client versions were not inventoried. [Book transformer](../../../../lib/book-transformer.ts) · [Restore rollout sequence](../s3-archive-restore-workflow-v2.md)

## Validation

- Default Jest suite: 591 passed. Its two gated suites (118 tests) were skipped by the default invocation.
- Database integration suite: 48 passed across seven suites on a fresh local PostgreSQL database, including the two new scenarios.
- Repository formatting, lint, TypeScript and the Next.js production build passed. The build warned about the middleware convention and dynamic filesystem tracing in `lib/media.ts`.
- Prisma client generation and all five migrations to a new local database passed with the refreshed dependencies.
- Both `npm audit --omit=dev` and `npm run security:audit` passed. Runtime evidence covers this lockfile and local application behavior.
