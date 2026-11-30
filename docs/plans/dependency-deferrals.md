# Dependency Deferrals

> **Created**: August 1, 2026
> **Status**: 3 open items. Two are blocked upstream; one is ours to schedule.
> **Security refresh**: November 29, 2026
> **History**: Carried forward from the completed
> [dependency major-upgrade ladder](../archive/completed-plans/dependency-major-upgrades.md)
> (Phases 1–6, Node 20→24, Prisma 7 + ESM, arm64/Graviton). Read that for the migration
> write-ups and for why these four were held back.

This is a **watch list**, not a plan. Each entry says what blocks it and what to re-check.
When one unblocks, give it its own branch, plan and PR — these are majors, not routine bumps.

---

## Ours to schedule

### `tailwindcss` 3 → 4

**Nothing external blocks this.** It is deferred purely on risk appetite.

- Tailwind 4 is a **CSS-first config overhaul**; we use `tailwind.config.ts`, which the new
  model replaces.
- Real UI-regression risk across the whole app. A green `validate:full` is **not** sufficient
  evidence here — this needs visual review (Storybook is the natural harness, plus a pass over
  dark mode, which every component is expected to support).
- Current: we are on 3.4.x; Tailwind is at 4.3.3 (Aug 1, 2026).

**When taken on**: its own plan doc, its own PR, and a deliberate visual diff — not folded into
another dependency pass.

---

## Blocked upstream

### `typescript` 5.9 → 7

**Blocked on typescript-eslint.** TS 7.0 (the Go-native compiler) is GA, but shipped without a
stable programmatic API, and typescript-eslint closed the support issue "not planned" pending
TS 7.1.

- Our lint gate runs `eslint-config-next/typescript`, i.e. typescript-eslint under the hood, so
  TS 7 **breaks `npm run lint`** outright.
- Re-verified Aug 1, 2026: TS is 7.0.2, but the latest `typescript-eslint` (8.65.0) still
  declares `"typescript": ">=4.8.4 <6.1.0"`. The ceiling has not moved.

**Re-check trigger**: TS 7.1 ships (~Oct 2026), or `typescript-eslint` raises its peer range.
Verify with `npm view typescript-eslint peerDependencies`.

### `eslint` 9 → 10

**Not blocked on its own, but coupled to TS 7.** eslint 10.8.0 is out and typescript-eslint 8.65
already accepts `^10.0.0`, so the peer story has improved.

Held back because there is no benefit to taking the plugin churn separately — no advisory
pressure, and the TS 7 work will touch the same surface. Do them together.

**Re-check trigger**: whenever TS 7 unblocks.

## Resolved security deferrals — November 29, 2026

The CI security audit exposed new advisories against the August dependency tree.
Compatible updates now clear every high/critical production advisory:

- Next.js **16.4.6** and matching ESLint config replace 16.2.x. Next now declares
  `sharp: ^0.35.5`, so our **Sharp 0.35.6** satisfies its range and is deduped into
  the optimizer. This resolves the earlier Sharp upgrade blocker. Next also
  bundles patched PostCSS **8.5.23**.
- Prisma CLI, client, and PostgreSQL adapter move together to **7.10.1**, which
  updates its vulnerable MySQL2 and DeepmergeTS dependencies.
- Zod moves to **4.6.7**. The lockfile also refreshes Fast URI **3.1.9**, Nano ID
  **3.3.20**, and Source Map JS **1.3.0** within their parent packages' ranges.
- `@prisma/config@7.10.1` still pins Effect **3.20.0**. A scoped npm override selects
  patched **3.22.1** for that package only. This fixes
  [GHSA-7589-6fvf-x4pw](https://github.com/advisories/GHSA-7589-6fvf-x4pw) without
  downgrading Prisma or overriding unrelated Effect consumers. Prisma generation,
  migrations, and the full application validation gate verify compatibility.

**Override removal trigger**: Prisma's config package pins a patched Effect
version (3.22.1 or later); remove the override after resolving and rechecking the
production audit and Prisma generation/migrations.

## Audit policy

`npm run security:audit` continues to block every unaccepted high/critical
production advisory. The five old Next/PostCSS/Sharp exceptions have been removed
from `scripts/audit-check.mjs`; none remain accepted. Do not add fixable advisories
as exceptions or downgrade packages to silence the audit.

At this refresh, `npm audit --omit=dev` reports **0 high, 0 critical, and 3 moderate**
findings. The moderate findings (`@smithy/middleware-compression`,
`baseline-browser-mapping`, and `fflate`) are below the existing CI blocking
threshold. Development-only audit findings are outside that production gate.
