# feat(ios): Add Recently Added to Browse using catalog addition date

> **Archived December 23, 2026:** Implementation and rollout follow-up closed per maintainer direction. Validation details below retain their original dates.

Status: Implemented locally and validated against a seeded backend on the iPhone 18 Pro simulator.

## Request

Add a "Recently Added" section under Browse, listing books newest first by when they were added to BookVault.

## Date semantics

Use the catalog addition/creation date, not publication/release date, metadata update time, or the date a user added a book to their personal Library. Investigate the existing `Book.createdAt` field and import behavior to confirm it represents the intended date and is preserved on reimport.

## Starting points

- `ios/BookVault/Views/Browse/BrowseView.swift`
- `app/api/books/route.ts`: currently orders the catalog by title.
- `prisma/schema.prisma`: Book.createdAt is distinct from personal Library addedAt.
- Review OpenAPI and Swift client generation if the API is extended.

## Acceptance criteria

- [x] Browse includes a clearly labeled Recently Added section that opens/displays catalog books newest first by their BookVault addition date.
- [x] Ordering is server-side across the catalog, not a client-side sort of only one fetched page.
- [x] Equal timestamps have a deterministic tie-breaker; pagination has a stable order.
- [x] Newly imported books appear in the right order after refresh; ordinary metadata edits/reimports do not make old books appear newly added.
- [x] Existing visibility rules apply, including exclusion of hidden books.
- [x] Loading, empty, retry/error, and refresh behavior are usable; existing Browse categories and detail navigation continue working.
- [x] Cover date semantics, descending order, timestamp ties/pagination, and unchanged default catalog behavior.

## Backward compatibility and rollout

- Existing released iOS apps must keep working without an update.
- Any API extension must be opt-in/additive (for example, an optional sort value or a separate endpoint). Keep existing default ordering, response structure, authentication, and pagination behavior.
- Do not rename/remove fields or introduce new requirements into existing client requests.
- Update API documentation/schema and affected generated clients if needed.
- Validate old-client request/response compatibility. Deploy backend support before an iOS client that requires it, and define safe behavior when the new client encounters an older server.

## Implementation and rollout

Browse opens a paginated Recently Added grid with links to book detail. The client requests `GET /api/books?sort=recentlyAdded`. The backend filters hidden books and orders by `Book.createdAt DESC, Book.id ASC` before applying the page offset. Prisma sets `Book.createdAt` when inserting the catalog row. Libation skips an existing ASIN on reimport, and ordinary metadata updates preserve that timestamp.

The rollout follow-up is closed per maintainer direction (December 23, 2026). Original compatibility requirement: deploy the backend before releasing the iOS change. Requests with no sort or with title ordering retain the existing response. The backend sends `appliedSort: "recentlyAdded"` only for the new order. An older server ignores the requested sort and omits the confirmation. In that case Browse displays a server update message with a retry button.

## Validation

- Before editing, 31 nearby backend unit tests and 10 PostgreSQL hidden-book tests passed. The pre-change simulator run passed 16 tests.
- After implementation, 15 PostgreSQL tests passed across the Recently Added and hidden-book suites. Four live catalog contract tests passed against a seeded local backend, including the original client request and the opt-in sort.
- OpenAPI validation and TypeScript checking passed. Swift models were regenerated with the repository-pinned generator.
- Swift tests cover the request query, older-server response, empty results, refresh, pagination and retry. The simulator UI test signed in to the seeded local backend, opened Recently Added, selected a book and returned from detail. The server confirmed the sorted page request with HTTP 200.
