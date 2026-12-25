# Importing audiobooks

Download your books using Libation, finish its download queue, and leave the
files in `~/Libation/Books`. Wait at least a minute after the last download. Connect
BeeDrive, then run these commands from the BookVault project directory:

```bash
npm run import:prod -- --dry-run
npm run import:prod
```

The dry run reads the folders and validates metadata. It does not copy, upload,
open the RDS firewall, query BookVault, or delete anything. Because it does not
query BookVault, it lists archive books even when they may already be imported.
Audio, copy, and S3 verification happen during the actual import.

## What the command does

1. Reads the BookVault catalog to identify existing ASINs.
2. Processes download folders, plus archive folders whose ASINs are missing from
   BookVault.
3. Requires one `.m4b` or `.mp3` and one `.jpg`, `.jpeg`, or `.png` cover per book.
   Checks audio with `ffprobe`, checks the runtime against metadata when provided,
   and rejects files modified in the last 60 seconds.
4. Reads the book's `.metadata.json`. If absent, reads the downloaded book's
   record from Libation's SQLite cache, including contributors, series, category
   ladders, description, runtime, and publication date. Writes a recovered
   sidecar in the archive only. The cache and original downloads are read-only
   until final source cleanup. Libation's settings are not changed.
5. Copies the whole book to `/Volumes/BeeDrive/Libation` using a temporary folder
   on that drive, verifies SHA-256 hashes, and publishes the finished directory.
   Existing archive copies must match; conflicting or incomplete copies are
   reported without overwriting them.
6. Uploads the book's files to `s3://book-vault-media/`, excluding `.cue`,
   `.DS_Store`, and `Icon*` files, as the previous script did. Selected audio,
   cover, and metadata files are always uploaded, including titles starting with
   “Icon”. Those excluded files
   are still preserved and verified on BeeDrive. Uploads use AWS CLI checksums,
   and are confirmed with object size and stored SHA-256 metadata. Matching
   uploads are skipped on retries. Legacy objects from the old script can be
   verified by their MD5 or default AWS multipart ETag.
7. Imports that book and verifies its ASIN and exact audio/cover paths in
   BookVault. No test users are seeded. Existing ASINs are not duplicated; a
   conflicting existing media path is an error.
8. Rechecks every original file and its archived copy, then deletes only the
   verified source files and removes their now-empty source folder. Newly added
   or changed files prevent cleanup. `--keep-source` disables source cleanup.

The RDS firewall is opened for the command and closed on normal exit, failures,
Ctrl-C, and SIGTERM. A local lock prevents overlapping runs of the new pipeline
against the same archive. Wait for any invocation of the previous upload script
to finish before starting this version.

## Prerequisites and configuration

- Project dependencies installed (`npm install`) and Prisma client generated.
- Python 3.9+, `ffprobe` (FFmpeg), and AWS CLI v2 with checksum support.
- AWS profile `book_vault` with the existing S3, Secrets Manager, and RDS
  security-group permissions. Database credentials come from
  `book-vault/database` in Secrets Manager unless `DATABASE_URL` is exported.
- BeeDrive mounted and its `Libation` directory already created. The command
  never creates a substitute archive directory when the drive is absent.

| Environment variable     | Default                                                     |
| ------------------------ | ----------------------------------------------------------- |
| `LIBATION_DOWNLOAD_PATH` | `~/Libation/Books`                                          |
| `MEDIA_DATA_PATH`        | `/Volumes/BeeDrive/Libation`                                |
| `LIBATION_DB_PATH`       | `~/Library/Application Support/Libation/LibationContext.db` |
| `S3_BUCKET`              | `book-vault-media`                                          |
| `AWS_PROFILE`            | `book_vault`                                                |
| `AWS_REGION`             | `us-east-1`                                                 |

`--source`, `--archive`, and `--libation-db` override the corresponding paths.
`LIBATION_PATH` continues to configure the separate local `npm run import`
command; the production workflow uses the explicit archive path for database
media URLs.

```bash
npm run import:prod -- --keep-source
npm run import:prod -- --source /another/downloads --archive /another/archive
```

For future full Audible metadata exports, enable Libation's “Save audiobook
metadata to metadata.json” setting. Cache recovery supplies the fields used by
BookVault, rather than the full original Audible API response; chapters come
from audio or cue files. The importer stores a one-based track number for playback
order and a separate title for display. “Opening Credits”, “Chapter 9.5”, and
part headings retain their source names. An untitled audio marker can take its
name from a CUE entry within one CD frame of its start time. A track with no
source title is labeled “Track N”. The cache reader currently supports Libation 14's SQLite
schema and reports an error if the schema is incompatible.

## Failures and retries

An upload or database failure leaves the source copies available. The command
reports failures per book, continues with other books, and exits nonzero if any
book fails. Rerun the same command after resolving the error; verified S3 uploads
and existing BookVault ASINs are reused. An archive book imported successfully
is skipped on later runs unless a source copy still needs cleanup.

A conflicting archive/S3 object is never silently replaced. An S3 object with an
unrecognized legacy checksum is also retained and reported for investigation.
Do not delete your source copies to work around a verification failure.

An abrupt power loss or SIGKILL can leave hidden `.bookvault-copy-*` staging
folders on BeeDrive; they are ignored on subsequent runs. Unfinished source
downloads remain available. Those uncatchable interruptions can also leave the
firewall open; use `npm run db:firewall:close` if necessary.

The command updates files, S3, and the catalog only when run. It does not schedule
background imports or alter Libation's own download status/file-location records.

## Validation

```bash
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s scripts/tests -v
npm test -- --runInBand __tests__/scripts/import-libation.test.ts
npm run type-check
```

The Python tests use temporary files and fake S3/database services, including
failed copies/uploads/imports, retry behavior, source changes, metadata recovery,
conflicts, and firewall cleanup. They do not access AWS or your audiobook files.
