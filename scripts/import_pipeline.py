#!/usr/bin/env python3
"""Copy completed Libation books, verify S3 uploads, import, then clean sources.

Only the production wrapper uses this pipeline; `npm run import` stays local.
All subprocess arguments are passed directly, never interpreted by a shell.
"""

import argparse
from contextlib import contextmanager
from dataclasses import dataclass
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import signal
import sqlite3
import subprocess
import sys
import tempfile
import time

from libation_metadata import cached_metadata


PROJECT = Path(__file__).resolve().parent.parent
ASIN = re.compile(r"\[([A-Z0-9]{10})\]$")
PART_SIZE = 8 * 1024 * 1024


@dataclass(frozen=True)
class Fingerprint:
    size: int
    sha256: str
    md5: str
    multipart: str
    mtime_ns: int


def fingerprint(file):
    if file.is_symlink() or not file.is_file():
        raise ValueError(f"Expected a regular file: {file}")
    before = file.stat()
    sha, md5 = hashlib.sha256(), hashlib.md5()
    chunks = []
    part_size = PART_SIZE
    while math.ceil(before.st_size / part_size) > 10000:
        part_size *= 2
    with file.open("rb") as stream:
        while block := stream.read(part_size):
            sha.update(block)
            md5.update(block)
            chunks.append(hashlib.md5(block).digest())
    after = file.stat()
    if (before.st_ino, before.st_dev, before.st_size, before.st_mtime_ns) != (
        after.st_ino, after.st_dev, after.st_size, after.st_mtime_ns
    ) or file.is_symlink():
        raise ValueError(f"File changed while reading; source retained: {file}")
    multipart = f"{hashlib.md5(b''.join(chunks)).hexdigest()}-{len(chunks)}"
    return Fingerprint(after.st_size, sha.hexdigest(), md5.hexdigest(), multipart,
                       after.st_mtime_ns)


def files_in(folder):
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError(f"Expected a regular book directory: {folder}")
    result = []
    for file in sorted(folder.iterdir()):
        if file.is_symlink() or not file.is_file():
            raise ValueError(f"Expected regular files only (no links/subdirectories): {file}")
        result.append(file)
    return result


def snapshot(folder):
    return {f.name: fingerprint(f) for f in files_in(folder)}


def matching(left, right):
    return left.size == right.size and left.sha256 == right.sha256


def validate_roots(source, archive):
    if archive.is_symlink() or not archive.is_dir():
        raise ValueError(f"Archive must already exist on the mounted drive: {archive}")
    volume = Path("/Volumes/BeeDrive")
    if archive.is_relative_to(volume) and not os.path.ismount(volume):
        raise ValueError("BeeDrive is not mounted; refusing to use a local substitute folder")
    if source.is_symlink():
        raise ValueError("Downloads directory must not be a symlink")
    source, archive = source.resolve(), archive.resolve()
    if source.is_relative_to(archive) or archive.is_relative_to(source):
        raise ValueError("Downloads and archive directories must be separate, non-nested paths")


def identify(folder):
    match = ASIN.search(folder.name)
    if match:
        return match[1]
    metadata = [f for f in files_in(folder) if f.name.endswith(".metadata.json")]
    if len(metadata) == 1:
        data = json.loads(metadata[0].read_text())
        asin = data.get("asin") if isinstance(data, dict) else None
        if isinstance(asin, str) and re.fullmatch(r"[A-Z0-9]{10}", asin):
            return asin
    raise ValueError(f"Cannot identify a unique ASIN in {folder}")


def metadata_for(folder, database, asin):
    sidecars = [f for f in files_in(folder) if f.name.endswith(".metadata.json")]
    if len(sidecars) > 1:
        raise ValueError(f"Multiple metadata files in {folder}")
    if sidecars:
        data = json.loads(sidecars[0].read_text())
        filename = sidecars[0].name
    else:
        data = cached_metadata(database, asin)
        filename = folder.name + ".metadata.json"
    if not isinstance(data, dict) or data.get("asin") != asin or not isinstance(
        data.get("title"), str
    ) or not data["title"].strip():
        raise ValueError(f"Metadata identity is missing or mismatched in {folder}")
    for field in ("authors", "narrators"):
        if not isinstance(data.get(field), list) or not data[field] or any(
            not isinstance(p, dict) or not isinstance(p.get("name"), str) or not p["name"].strip()
            for p in data[field]
        ):
            raise ValueError(f"Missing {field} metadata for {asin}")
    if not data.get("publisher") and data.get("publisher_name"):
        data["publisher"] = data["publisher_name"]
    return filename, data, not sidecars


def media_files(folder):
    files = files_in(folder)
    audio = [f for f in files if f.suffix.lower() in (".m4b", ".mp3")]
    covers = [f for f in files if f.suffix.lower() in (".jpg", ".jpeg", ".png")]
    if len(audio) != 1 or len(covers) != 1:
        raise ValueError(f"Expected one audio file and one cover in {folder}")
    return audio[0].name, covers[0].name


def validate_audio(file, metadata):
    result = subprocess.run([
        "ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_type",
        "-of", "json", str(file)
    ], check=True, capture_output=True, text=True, timeout=60)
    probe = json.loads(result.stdout)
    seconds = float(probe.get("format", {}).get("duration", 0))
    if not math.isfinite(seconds) or seconds <= 0 or not any(
        s.get("codec_type") == "audio" for s in probe.get("streams", [])
    ):
        raise ValueError(f"Audio is incomplete or unreadable: {file}")
    expected = float(metadata.get("runtime_length_min") or 0) * 60
    if expected and abs(seconds - expected) > max(120, expected * 0.05):
        raise ValueError(f"Audio duration does not match metadata: {file}")


def copy_verified(source, destination, manifest):
    if destination.is_symlink():
        raise ValueError(f"Archive book folder is a symlink: {destination}")
    if destination.exists():
        files_in(destination)
        for name, info in manifest.items():
            target = destination / name
            if not target.exists() or not matching(info, fingerprint(target)):
                raise ValueError(f"Archive conflict/incomplete copy; refusing to overwrite: {target}")
    else:
        # Publish the entire verified folder at once. No hard links are needed
        # (BeeDrive may be exFAT). An interrupted copy leaves only a hidden stage;
        # a retry starts afresh without mistaking it for a finished book.
        with tempfile.TemporaryDirectory(prefix=".bookvault-copy-", dir=destination.parent) as stage:
            stage = Path(stage)
            for name, info in manifest.items():
                shutil.copy2(source / name, stage / name)
                if not matching(info, fingerprint(stage / name)):
                    raise ValueError(f"Copy verification failed for {name}; source retained")
            if snapshot(source) != manifest:
                raise ValueError(f"Source changed during copying; source retained: {source}")
            if destination.exists():
                raise ValueError(f"Destination appeared during copying: {destination}")
            stage.rename(destination)
    current = snapshot(source)
    if current != manifest:
        raise ValueError(f"Source changed during copying; source retained: {source}")


def write_metadata(folder, filename, metadata):
    target = folder / filename
    if target.exists():
        return
    payload = json.dumps(metadata, ensure_ascii=False, indent=2) + "\n"
    fd, temporary = tempfile.mkstemp(prefix=".bookvault-metadata-", dir=folder.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            stream.write(payload)
            stream.flush()
            os.fsync(stream.fileno())
        if target.exists():
            raise ValueError(f"Metadata appeared during recovery: {target}")
        os.rename(temporary, target)
    finally:
        Path(temporary).unlink(missing_ok=True)


def cleanup_source(source, destination, manifest):
    if snapshot(source) != manifest:
        raise ValueError(f"Source changed since copying; retaining it: {source}")
    for name, info in manifest.items():
        if not matching(info, fingerprint(destination / name)):
            raise ValueError(f"Archive changed; retaining source: {source / name}")
    # Delete only the verified files. Never recursively delete the source folder:
    # files added by Libation since verification must survive.
    for name, info in manifest.items():
        file = source / name
        if file.is_symlink() or file.stat().st_mtime_ns != info.mtime_ns:
            raise ValueError(f"Source changed before cleanup; retaining: {file}")
        file.unlink()
    source.rmdir()


def uploadable(name):
    return not (name.endswith(".cue") or name.startswith("Icon") or name == ".DS_Store")


class Aws:
    def __init__(self, profile, region, bucket):
        self.profile, self.region, self.bucket = profile, region, bucket

    def call(self, *args):
        return subprocess.run([
            "aws", *args, "--profile", self.profile, "--region", self.region,
        ], capture_output=True, text=True, env={**os.environ, "AWS_PAGER": ""})

    def json(self, *args):
        result = self.call(*args, "--output", "json")
        if result.returncode:
            raise RuntimeError(result.stderr.strip())
        return json.loads(result.stdout)

    def head(self, key):
        result = self.call("s3api", "head-object", "--bucket", self.bucket, "--key", key)
        if result.returncode:
            if "(404)" in result.stderr or "(NoSuchKey)" in result.stderr:
                return None
            raise RuntimeError(result.stderr.strip())
        return json.loads(result.stdout)

    def ensure_file(self, file, key, info):
        head = self.head(key)
        if head is not None:
            etag = head.get("ETag", "").strip('"')
            recorded = head.get("Metadata", {}).get("bookvault-sha256")
            if head.get("ContentLength") == info.size and (
                recorded == info.sha256 or (not recorded and etag in (info.md5, info.multipart))
            ):
                print(f"  S3 verified, skipping upload: {key}", flush=True)
                return
            raise ValueError(f"S3 object differs or cannot be verified; refusing overwrite: {key}")
        print(f"  Uploading: {key}", flush=True)
        # CLI handles multipart uploads and validates transport checksums. Store
        # the full-file digest so retries can verify multipart objects cheaply.
        result = self.call(
            "s3", "cp", str(file), f"s3://{self.bucket}/{key}", "--only-show-errors",
            "--checksum-algorithm", "SHA256", "--metadata", f"bookvault-sha256={info.sha256}"
        )
        if result.returncode:
            raise RuntimeError(result.stderr.strip())
        head = self.head(key)
        if not head or head.get("ContentLength") != info.size or (
            head.get("Metadata", {}).get("bookvault-sha256") != info.sha256
        ):
            raise ValueError(f"S3 verification failed for {key}; source retained")
        if fingerprint(file) != info:
            raise ValueError(f"Archive changed during upload; source retained: {file}")


class Database:
    def call(self, *args):
        result = subprocess.run([
            str(PROJECT / "node_modules/.bin/tsx"),
            str(PROJECT / "scripts/import-production-db.ts"), *map(str, args)
        ], cwd=PROJECT, check=True, capture_output=True, text=True)
        for line in result.stdout.splitlines():
            if line.startswith("BOOKVAULT_RESULT="):
                return json.loads(line.removeprefix("BOOKVAULT_RESULT="))
            print(line, flush=True)
        raise RuntimeError("Database helper did not confirm success; source retained")

    def books(self):
        return {b["asin"]: b for b in self.call("list")}

    def import_book(self, archive, name, metadata_file, audio, cover):
        return self.call("import", archive, name, metadata_file, audio, cover)


def process_book(folder, source, args, aws, database):
    asin = identify(folder)
    destination = args.archive / folder.name
    input_folder = folder
    if source and destination.is_dir():
        remaining = files_in(source)
        if not any(f.suffix.lower() in (".m4b", ".mp3") for f in remaining) or not any(
            f.suffix.lower() in (".jpg", ".jpeg", ".png") for f in remaining
        ):
            # Cleanup may have been interrupted after deleting some originals.
            # Reverify the complete archive/S3/DB before deleting any remainder.
            input_folder = destination
    metadata_name, metadata, recovered = metadata_for(input_folder, args.libation_db, asin)
    audio, cover = media_files(input_folder)
    if args.dry_run:
        action = "Copy, upload, import" if source else "Upload, import"
        print(f"{action}: {folder.name}" + (" (recover metadata from Libation)" if recovered else ""))
        return
    if any(time.time() - f.stat().st_mtime < args.min_file_age for f in files_in(folder)):
        raise ValueError(f"Download files are too recent; retry after downloads finish: {folder}")
    validate_audio(input_folder / audio, metadata)
    manifest = snapshot(folder)
    if source:
        copy_verified(source, destination, manifest)
    if recovered:
        write_metadata(destination, metadata_name, metadata)
        print(f"  Recovered metadata: {destination / metadata_name}", flush=True)
    # A previous attempt may have recovered a sidecar in the destination.
    # Validate that file as well before publishing any database record.
    metadata_name, _, _ = metadata_for(destination, args.libation_db, asin)
    archived = snapshot(destination)
    for name, info in archived.items():
        # Finder's Icon* exclusion must never exclude a real media/metadata
        # filename, e.g. an audiobook titled "Iconoclast".
        if name in (audio, cover, metadata_name) or uploadable(name):
            aws.ensure_file(destination / name, f"{destination.name}/{name}", info)
    # Verify the full archive again before creating the database entry.
    if snapshot(destination) != archived:
        raise ValueError(f"Archive changed; source retained: {destination}")
    book = database.import_book(args.archive, destination.name, metadata_name, audio, cover)
    if not book or book.get("asin") != asin or book.get("audioUrl") != f"{destination.name}/{audio}" or (
        book.get("coverUrl") != f"{destination.name}/{cover}"
    ):
        raise ValueError(f"Database did not confirm matching media paths for {asin}; source retained")
    print(f"  BookVault verified: {metadata['title']}", flush=True)
    if source and not args.keep_source:
        cleanup_source(source, destination, manifest)
        print(f"  Removed verified source copy: {source}", flush=True)


def folders(root):
    if not root.exists():
        return []
    result = []
    for item in sorted(root.iterdir()):
        if item.name.startswith("."):
            continue
        if item.is_symlink():
            raise ValueError(f"Book folder must not be a symlink: {item}")
        if item.is_dir():
            result.append(item)
        elif item.suffix.lower() in (".mp3", ".m4b", ".json"):
            raise ValueError(f"Place each downloaded book in its own folder: {item}")
    return result


def run(args, aws=None, database=None):
    validate_roots(args.source, args.archive)
    source_folders = folders(args.source)
    known = {} if args.dry_run else database.books()
    pending = [(folder, folder) for folder in source_folders]
    names = {f.name for f in source_folders}
    for folder in folders(args.archive):
        if folder.name in names:
            continue
        asin = identify(folder)
        existing = known.get(asin)
        if existing:
            continue
        pending.append((folder, None))
    failed = 0
    for folder, source in pending:
        print(f"\n==> {folder.name}", flush=True)
        try:
            process_book(folder, source, args, aws, database)
        except (ValueError, OSError, RuntimeError, sqlite3.Error, subprocess.SubprocessError) as error:
            failed += 1
            detail = error.stderr if isinstance(error, subprocess.CalledProcessError) else str(error)
            print(f"ERROR: {detail}\nSource files retained; rerun to retry.", file=sys.stderr, flush=True)
    print(f"\n{'Dry run' if args.dry_run else 'Import'}: {len(pending) - failed} succeeded, {failed} failed.")
    return 1 if failed else 0


@contextmanager
def run_lock(archive):
    key = hashlib.sha256(str(archive.resolve()).encode()).hexdigest()[:20]
    with open(Path(tempfile.gettempdir()) / f"bookvault-import-{key}.lock", "a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError("Another BookVault import is running for this archive") from error
        yield


@contextmanager
def production_connection(aws):
    firewall = PROJECT / "scripts/db-firewall.sh"
    opened = False
    original_url = os.environ.get("DATABASE_URL")
    try:
        # The firewall helper uses the same AWS profile/region overrides.
        # Attempt cleanup even if the open command was interrupted after granting access.
        opened = True
        subprocess.run([str(firewall), "open"], check=True)
        if not original_url:
            secret = aws.json("secretsmanager", "get-secret-value", "--secret-id",
                              "book-vault/database")
            url = json.loads(secret["SecretString"]).get("DATABASE_URL")
            if not url:
                raise ValueError("Database secret did not contain DATABASE_URL")
            os.environ["DATABASE_URL"] = url
        yield
    finally:
        if original_url is None:
            os.environ.pop("DATABASE_URL", None)
        if opened:
            result = subprocess.run([str(firewall), "close"])
            if result.returncode:
                raise RuntimeError("Could not close RDS firewall; run npm run db:firewall:close")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path(os.environ.get(
        "LIBATION_DOWNLOAD_PATH", str(Path.home() / "Libation/Books"))))
    parser.add_argument("--archive", type=Path, default=Path(os.environ.get(
        "MEDIA_DATA_PATH", "/Volumes/BeeDrive/Libation")))
    parser.add_argument("--libation-db", type=Path, default=Path(os.environ.get(
        "LIBATION_DB_PATH", str(Path.home() / "Library/Application Support/Libation/LibationContext.db"))))
    parser.add_argument("--dry-run", action="store_true", help="Inspect only; no copies, AWS, DB changes or cleanup")
    parser.add_argument("--keep-source", action="store_true", help="Keep source files after a successful import")
    parser.add_argument("--min-file-age", type=float, default=60, help="Minimum file age in seconds (default 60)")
    args = parser.parse_args()
    args.source, args.archive = args.source.expanduser().absolute(), args.archive.expanduser().absolute()
    args.libation_db = args.libation_db.expanduser().absolute()
    try:
        validate_roots(args.source, args.archive)
        if args.dry_run:
            print("READ ONLY: all archive folders are shown; existing BookVault entries are not queried.")
            return run(args)
        aws = Aws(os.environ.get("AWS_PROFILE", "book_vault"),
                  os.environ.get("AWS_REGION", "us-east-1"),
                  os.environ.get("S3_BUCKET", "book-vault-media"))
        for tool in ("aws", "ffprobe"):
            if not shutil.which(tool):
                raise ValueError(f"Required command not found: {tool}")
        with run_lock(args.archive), production_connection(aws):
            return run(args, aws, Database())
    except (ValueError, OSError, RuntimeError, sqlite3.Error, subprocess.SubprocessError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    sys.exit(main())
