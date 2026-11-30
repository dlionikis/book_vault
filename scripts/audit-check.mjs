#!/usr/bin/env node
/**
 * Fail CI on new high/critical production advisories.
 *
 * Usage:
 *   node scripts/audit-check.mjs          # fail if an unaccepted high/critical exists
 *   node scripts/audit-check.mjs --list   # print current findings, exit 0
 *
 * Exceptions must be reviewed, genuinely unfixable, and documented in
 * docs/plans/dependency-deferrals.md. Remove them when patched versions exist.
 */

import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const execFileAsync = promisify(execFile);

/**
 * No current exceptions: the November 2026 dependency refresh clears the
 * previously accepted Next/PostCSS/Sharp advisories. An empty list also catches
 * a future lockfile regression to those vulnerable versions.
 */
const ACCEPTED = {};

const BLOCKING = new Set(['high', 'critical']);

/** `npm audit` exits non-zero when it finds anything, so tolerate that. */
async function runAudit() {
  try {
    const { stdout } = await execFileAsync('npm', ['audit', '--production', '--json'], {
      maxBuffer: 32 * 1024 * 1024,
    });
    return JSON.parse(stdout);
  } catch (error) {
    if (error.stdout) return JSON.parse(error.stdout);
    throw error;
  }
}

/** Collect blocking advisories as `{ id, severity, module, title }`. */
function collectFindings(report) {
  const found = new Map();

  for (const vuln of Object.values(report.vulnerabilities ?? {})) {
    if (!BLOCKING.has(vuln.severity)) continue;

    for (const via of vuln.via ?? []) {
      // String entries are transitive pointers to another package's advisory;
      // the object entries carry the actual GHSA.
      if (typeof via !== 'object' || !via.url) continue;

      const id = via.url.split('/').pop();
      if (!found.has(id)) {
        found.set(id, {
          id,
          severity: via.severity ?? vuln.severity,
          module: via.name ?? vuln.name,
          title: via.title ?? '(no title)',
        });
      }
    }
  }

  return [...found.values()].sort((a, b) => a.id.localeCompare(b.id));
}

const findings = collectFindings(await runAudit());
const listOnly = process.argv.includes('--list');

if (listOnly) {
  if (findings.length === 0) {
    console.log('No high/critical advisories.');
  }
  for (const f of findings) {
    const mark = ACCEPTED[f.id] ? 'accepted' : 'NEW';
    console.log(`[${mark}] ${f.id} ${f.severity} ${f.module} — ${f.title}`);
  }
  process.exit(0);
}

const unaccepted = findings.filter((f) => !ACCEPTED[f.id]);
const seen = new Set(findings.map((f) => f.id));
const stale = Object.keys(ACCEPTED).filter((id) => !seen.has(id));

for (const f of findings.filter((f) => ACCEPTED[f.id])) {
  console.log(`✔ accepted  ${f.id}  ${f.module} — ${ACCEPTED[f.id]}`);
}

if (stale.length > 0) {
  // Not a failure: a fixed advisory should not break the build. But the entry is
  // now dead weight and should be deleted.
  console.log('');
  console.log('ℹ️  These allowlist entries no longer appear and can be removed:');
  for (const id of stale) console.log(`   ${id}  (${ACCEPTED[id]})`);
}

if (unaccepted.length > 0) {
  console.error('');
  console.error(`❌ ${unaccepted.length} unaccepted high/critical advisory(ies):`);
  for (const f of unaccepted) {
    console.error(`   ${f.id}  ${f.severity}  ${f.module} — ${f.title}`);
    console.error(`   https://github.com/advisories/${f.id}`);
  }
  console.error('');
  console.error('Fix it, or — if it is genuinely unfixable — add it to ACCEPTED in');
  console.error('scripts/audit-check.mjs with a reason, and document it in');
  console.error('docs/plans/dependency-deferrals.md.');
  process.exit(1);
}

console.log('');
console.log('✅ No new high/critical advisories.');
