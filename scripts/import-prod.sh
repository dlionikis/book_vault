#!/usr/bin/env bash
# Copy Libation downloads to BeeDrive, verify S3, import, then clean sources.
# Usage: npm run import:prod -- [--dry-run] [--keep-source]
# Overrides: LIBATION_DOWNLOAD_PATH, MEDIA_DATA_PATH, LIBATION_DB_PATH,
#            S3_BUCKET, AWS_PROFILE, AWS_REGION, DATABASE_URL.
set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec python3 "${SCRIPT_DIR}/import_pipeline.py" "$@"
