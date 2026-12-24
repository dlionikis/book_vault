# Investigating slow iPhone downloads

> **Archived December 23, 2026:** Investigation closed per maintainer direction. The capture procedure and observations below are historical; no additional root-cause finding or new diagnostic run is claimed.

The diagnostic build records existing download behavior; it does not change
session configuration, task priority, or concurrency. Ordinary builds leave
capture disabled. Enable it with the `DOWNLOAD_DIAGNOSTICS` Swift compilation
condition when building the production scheme:

```bash
xcodebuild build -project ios/BookVault.xcodeproj \
  -scheme BookVault-Production -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/bookvault-download-diagnostics-device \
  API_BASE_URL=https://bookvault.lionikis.com \
  'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) DOWNLOAD_DIAGNOSTICS'
```

The provisioning profile recorded for the December 2026 ad-hoc build was
`ad-hoc-2026-12-01`. Select a valid profile for the target device when
exporting a diagnostic build. Verify the completed build before
installing it. Let existing transfers finish before replacing the installed app.
Installing an update preserves its app data; do not uninstall it as part of this
investigation.

## Capture and interpretation

Logs are in the app's `Library/Caches/DownloadDiagnostics/events.jsonl`, with one
previous log retained after rotation. Each log has a 2 MB rotation threshold.
Only download identifiers, sanitized URL host/path, task state, byte counts,
selected response fields, and connection measurements are recorded. Signed URL
query parameters, authentication headers, and error messages are excluded.

Events include requests, task starts, app foreground/background transitions,
reattachment, user cancellation/pause/resume, connectivity waits, file receipt,
completion/error codes, and final URLSession connection metrics. Progress is
sampled at most once every two seconds per task. While foregrounded, task state
is also sampled every five seconds, including when a task receives no bytes.
Task state values are `0` running, `1` suspended, `2` canceling, and `3` completed.

Final connection metrics include protocol, remote address, cellular/expensive/
constrained/proxy flags, connection reuse, response bytes, redirects, and timing.
Metrics are delivered when the task finishes; they are not a live trace. While
iOS suspends the app, progress callbacks may be delayed. Compare temporary-file
growth using the device CLI when investigating background behavior.

For a paired device with an accessible developer app container:

```bash
xcrun devicectl device copy from --device DEVICE_ID \
  --domain-type appDataContainer --domain-identifier com.bookvault.BookVault \
  --source Library/Caches/DownloadDiagnostics \
  --destination /tmp/bookvault-download-capture
```

## Reproduce the ordering issue

The initial report on December 4, 2026 was: Book 2 started first, Book 3 started
second and completed quickly, and Book 2 appeared to wait before continuing very
slowly. Nothing was playing. Foregrounding the app did not resolve it. The real
Book 2 temporary file grew at approximately 0.42 MB/s in one 44-second sample;
the same 754 MB S3 object downloaded in Safari on the same phone in under 20
seconds. This establishes a difference between transfers, not its cause.

Use the same phone/network and record each trial's start time:

1. Book 2 alone, foregrounded.
2. Book 2 then Book 3, foregrounded.
3. Book 3 then Book 2, foregrounded.
4. Repeat the affected order, then background the app after both tasks start.

Remove only the relevant completed offline copies through BookVault before
repeating a trial; the download manager skips already-downloaded books. Keep
each capture before repeating. Compare which task receives bytes, whether the
other task is suspended or running without progress, and whether slowdown follows
the book, start order, connection reuse, or lifecycle transition. Do not assume a
priority or concurrency change is a fix before collecting this evidence.
