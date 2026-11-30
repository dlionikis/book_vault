"""Safety and recovery tests; use temporary files and fake cloud/DB services."""

import argparse
from contextlib import redirect_stdout, redirect_stderr
import io
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import import_pipeline as pipeline
from libation_metadata import cached_metadata


ASIN = "B09D1XMPT3"
FOLDER = f"A book with spaces & quotes' [{ASIN}]"
METADATA = {
    "asin": ASIN, "title": "A book", "authors": [{"name": "Author"}],
    "narrators": [{"name": "Narrator"}], "series": [], "runtime_length_min": 10,
}


class FakeAws(pipeline.Aws):
    def __init__(self):
        super().__init__("test", "us-east-1", "test-bucket")
        self.objects = {}
        self.uploads = []
        self.fail = False

    def head(self, key):
        return self.objects.get(key)

    def call(self, *args):
        if self.fail:
            return subprocess.CompletedProcess(args, 1, "", "Upload failed")
        file = Path(args[2])
        key = args[3].removeprefix("s3://test-bucket/")
        digest = args[args.index("--metadata") + 1].split("=", 1)[1]
        self.uploads.append(key)
        self.objects[key] = {"ContentLength": file.stat().st_size,
                             "Metadata": {"bookvault-sha256": digest}}
        return subprocess.CompletedProcess(args, 0, "", "")


class FakeDatabase:
    def __init__(self):
        self.records = {}
        self.imports = []
        self.fail = False
        self.wrong_paths = False

    def books(self):
        return self.records

    def import_book(self, archive, name, metadata_file, audio, cover):
        self.imports.append(name)
        if self.fail:
            raise RuntimeError("DB import failed")
        book = {"asin": ASIN, "audioUrl": f"{name}/{audio}", "coverUrl": f"{name}/{cover}"}
        if self.wrong_paths:
            book["audioUrl"] = "another/file.m4b"
        self.records[ASIN] = book
        return book


def create_cache(file, status=1):
    with sqlite3.connect(file) as conn:
        conn.executescript('''
            CREATE TABLE Books (BookId, AudibleProductId, Title, Subtitle,
                Description, LengthInMinutes, DatePublished);
            CREATE TABLE UserDefinedItem (BookId, BookStatus);
            CREATE TABLE Contributors (ContributorId, Name, AudibleContributorId);
            CREATE TABLE BookContributor (BookId, ContributorId, Role, "Order");
            CREATE TABLE Series (SeriesId, Name, AudibleSeriesId);
            CREATE TABLE SeriesBook (BookId, SeriesId, "Order");
            CREATE TABLE Categories (CategoryId, AudibleCategoryId, Name);
            CREATE TABLE BookCategory (BookId, CategoryLadderId);
            CREATE TABLE CategoryCategoryLadder
                (_categoriesCategoryId, _categoryLaddersCategoryLadderId);
        ''')
        conn.execute("INSERT INTO Books VALUES (1, ?, 'Cached title', '', 'Description', 10, '2026-01-01')", (ASIN,))
        conn.execute("INSERT INTO UserDefinedItem VALUES (1, ?)", (status,))
        conn.executescript('''
            INSERT INTO Contributors VALUES (1, 'Author', 'AUTH123456');
            INSERT INTO Contributors VALUES (2, 'Narrator', NULL);
            INSERT INTO Contributors VALUES (3, 'Publisher', NULL);
            INSERT INTO BookContributor VALUES (1, 1, 1, 0);
            INSERT INTO BookContributor VALUES (1, 2, 2, 0);
            INSERT INTO BookContributor VALUES (1, 3, 3, 0);
            INSERT INTO Series VALUES (1, 'Series', 'SERIES1234');
            INSERT INTO SeriesBook VALUES (1, 1, '2.5');
            INSERT INTO Categories VALUES (10, 'cat-root', 'Fiction');
            INSERT INTO Categories VALUES (2, 'cat-child', 'Fantasy');
            INSERT INTO BookCategory VALUES (1, 1);
            INSERT INTO CategoryCategoryLadder VALUES (10, 1);
            INSERT INTO CategoryCategoryLadder VALUES (2, 1);
        ''')


class PipelineTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "downloads"
        self.archive = self.root / "archive"
        self.source.mkdir()
        self.archive.mkdir()
        self.folder = self.source / FOLDER
        self.folder.mkdir()
        (self.folder / "audio.m4b").write_bytes(b"test audio")
        (self.folder / "cover.jpg").write_bytes(b"test cover")
        (self.folder / "chapters.cue").write_text("chapters")
        (self.folder / "book.metadata.json").write_text(json.dumps(METADATA))
        self.args = argparse.Namespace(source=self.source, archive=self.archive,
            libation_db=self.root / "cache.db", dry_run=False, keep_source=False, min_file_age=0)
        self.aws = FakeAws()
        self.db = FakeDatabase()
        self.audio_patch = patch.object(pipeline, "validate_audio")
        self.audio_patch.start()
        self.output = io.StringIO()
        self.stdout = redirect_stdout(self.output)
        self.stderr = redirect_stderr(self.output)
        self.stdout.__enter__()
        self.stderr.__enter__()

    def tearDown(self):
        self.stderr.__exit__(None, None, None)
        self.stdout.__exit__(None, None, None)
        self.audio_patch.stop()
        self.temp.cleanup()

    def run_pipeline(self):
        return pipeline.run(self.args, self.aws, self.db)

    def test_success_verifies_archive_s3_db_before_deleting_source(self):
        self.assertEqual(self.run_pipeline(), 0)
        self.assertFalse(self.folder.exists())
        self.assertEqual((self.archive / FOLDER / "audio.m4b").read_bytes(), b"test audio")
        self.assertEqual(len(self.aws.uploads), 3)
        self.assertFalse(any(key.endswith(".cue") for key in self.aws.uploads))
        self.assertEqual(self.db.records[ASIN]["audioUrl"], FOLDER + "/audio.m4b")

    def test_s3_failure_retains_source_and_does_not_import(self):
        self.aws.fail = True
        self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue((self.folder / "audio.m4b").exists())
        self.assertEqual(self.db.imports, [])

    def test_icon_prefix_exclusion_never_skips_actual_media_or_metadata(self):
        (self.folder / "audio.m4b").rename(self.folder / "Iconoclast.m4b")
        (self.folder / "cover.jpg").rename(self.folder / "Iconoclast.jpg")
        (self.folder / "book.metadata.json").rename(self.folder / "Iconoclast.metadata.json")
        self.assertEqual(self.run_pipeline(), 0)
        for name in ("Iconoclast.m4b", "Iconoclast.jpg", "Iconoclast.metadata.json"):
            self.assertIn(FOLDER + "/" + name, self.aws.uploads)
        self.assertFalse(self.folder.exists())

    def test_successful_upload_with_bad_remote_verification_retains_source(self):
        with patch.object(self.aws, "head", side_effect=[None, {"ContentLength": 1}]):
            self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.db.imports, [])

    def test_db_failure_retries_without_reuploading_then_cleans_source(self):
        self.db.fail = True
        self.assertEqual(self.run_pipeline(), 1)
        uploaded = list(self.aws.uploads)
        self.assertTrue(self.folder.exists())
        self.db.fail = False
        self.assertEqual(self.run_pipeline(), 0)
        self.assertEqual(self.aws.uploads, uploaded)
        self.assertFalse(self.folder.exists())

    def test_archive_conflict_does_not_overwrite_or_delete(self):
        destination = self.archive / FOLDER
        destination.mkdir()
        (destination / "audio.m4b").write_bytes(b"different audio")
        self.assertEqual(self.run_pipeline(), 1)
        self.assertEqual((destination / "audio.m4b").read_bytes(), b"different audio")
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.aws.uploads, [])

    def test_s3_conflict_does_not_overwrite_or_delete(self):
        self.aws.objects[FOLDER + "/audio.m4b"] = {"ContentLength": 1, "ETag": '"different"'}
        self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.db.imports, [])

    def test_wrong_database_paths_retain_source(self):
        self.db.wrong_paths = True
        self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue((self.folder / "audio.m4b").exists())

    def test_keep_source_and_rerun_do_not_upload_again(self):
        self.args.keep_source = True
        self.assertEqual(self.run_pipeline(), 0)
        uploaded = list(self.aws.uploads)
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.run_pipeline(), 0)
        self.assertEqual(self.aws.uploads, uploaded)

    def test_interrupted_cleanup_reverifies_archive_and_removes_only_matching_remainder(self):
        self.args.keep_source = True
        self.assertEqual(self.run_pipeline(), 0)
        uploaded = list(self.aws.uploads)
        (self.folder / "audio.m4b").unlink()
        (self.folder / "book.metadata.json").unlink()
        self.args.keep_source = False
        self.assertEqual(self.run_pipeline(), 0)
        self.assertFalse(self.folder.exists())
        self.assertEqual(self.aws.uploads, uploaded)

    def test_interrupted_cleanup_with_changed_remainder_retains_it(self):
        self.args.keep_source = True
        self.assertEqual(self.run_pipeline(), 0)
        (self.folder / "audio.m4b").unlink()
        (self.folder / "cover.jpg").write_bytes(b"changed since import")
        self.args.keep_source = False
        self.assertEqual(self.run_pipeline(), 1)
        self.assertEqual((self.folder / "cover.jpg").read_bytes(), b"changed since import")

    def test_dry_run_has_no_file_cloud_or_db_mutations(self):
        self.args.dry_run = True
        before = pipeline.snapshot(self.folder)
        with patch.object(self.db, "books", side_effect=AssertionError("No DB allowed")):
            self.assertEqual(self.run_pipeline(), 0)
        self.assertEqual(pipeline.snapshot(self.folder), before)
        self.assertEqual(list(self.archive.iterdir()), [])
        self.assertEqual(self.aws.uploads, [])

    def test_missing_metadata_recovered_only_in_archive(self):
        (self.folder / "book.metadata.json").unlink()
        create_cache(self.args.libation_db)
        self.args.keep_source = True
        before = self.args.libation_db.read_bytes()
        self.assertEqual(self.run_pipeline(), 0)
        self.assertFalse(any(self.folder.glob("*.metadata.json")))
        data = json.loads((self.archive / FOLDER / (FOLDER + ".metadata.json")).read_text())
        self.assertEqual(data["title"], "Cached title")
        self.assertEqual(data["publisher"], "Publisher")
        self.assertEqual(data["authors"], [{"name": "Author", "asin": "AUTH123456"}])
        self.assertEqual(data["series"][0]["sequence"], "2.5")
        self.assertEqual([c["name"] for c in data["category_ladders"][0]["ladder"]], ["Fiction", "Fantasy"])
        self.assertEqual(self.args.libation_db.read_bytes(), before)

    def test_already_moved_archive_book_can_recover_and_import(self):
        (self.folder / "book.metadata.json").unlink()
        create_cache(self.args.libation_db)
        self.folder.rename(self.archive / FOLDER)
        self.assertEqual(self.run_pipeline(), 0)
        self.assertIn(ASIN, self.db.records)

    def test_missing_cache_retains_source(self):
        (self.folder / "book.metadata.json").unlink()
        self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.aws.uploads, [])

    def test_not_downloaded_cache_record_is_rejected(self):
        (self.folder / "book.metadata.json").unlink()
        create_cache(self.args.libation_db, status=0)
        self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue(self.folder.exists())

    def test_corrupt_copy_is_not_published_or_uploaded(self):
        def corrupt_copy(source, destination):
            Path(destination).write_bytes(b"corrupt")
        with patch.object(pipeline.shutil, "copy2", side_effect=corrupt_copy):
            self.assertEqual(self.run_pipeline(), 1)
        self.assertFalse((self.archive / FOLDER).exists())
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.aws.uploads, [])

    def test_interrupted_copy_leaves_source_and_no_published_archive(self):
        with patch.object(pipeline.shutil, "copy2", side_effect=KeyboardInterrupt()):
            with self.assertRaises(KeyboardInterrupt):
                self.run_pipeline()
        self.assertTrue((self.folder / "audio.m4b").exists())
        self.assertFalse((self.archive / FOLDER).exists())
        self.assertEqual(self.aws.uploads, [])

    def test_changed_source_after_database_success_is_retained(self):
        original = self.db.import_book
        def import_and_change(*args):
            result = original(*args)
            (self.folder / "new-file.json").write_text("arrived later")
            return result
        with patch.object(self.db, "import_book", side_effect=import_and_change):
            self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue((self.folder / "new-file.json").exists())
        self.assertTrue((self.folder / "audio.m4b").exists())

    def test_changed_archive_after_database_success_retains_source(self):
        original = self.db.import_book
        def import_and_change(*args):
            result = original(*args)
            (self.archive / FOLDER / "audio.m4b").write_bytes(b"changed")
            return result
        with patch.object(self.db, "import_book", side_effect=import_and_change):
            self.assertEqual(self.run_pipeline(), 1)
        self.assertEqual((self.folder / "audio.m4b").read_bytes(), b"test audio")

    def test_recent_files_are_deferred_without_upload_or_copy(self):
        self.args.min_file_age = 60
        self.assertEqual(self.run_pipeline(), 1)
        self.assertEqual(list(self.archive.iterdir()), [])
        self.assertEqual(self.aws.uploads, [])

    def test_symlink_inside_source_is_rejected(self):
        (self.folder / "link").symlink_to(self.folder / "audio.m4b")
        self.assertEqual(self.run_pipeline(), 1)
        self.assertTrue(self.folder.exists())
        self.assertEqual(self.aws.uploads, [])

    def test_nested_or_missing_archive_is_rejected(self):
        with self.assertRaises(ValueError):
            pipeline.validate_roots(self.source, self.root / "not-mounted")
        with self.assertRaises(ValueError):
            pipeline.validate_roots(self.source, self.folder)

    def test_lock_prevents_overlapping_runs(self):
        with pipeline.run_lock(self.archive):
            with self.assertRaises(ValueError):
                with pipeline.run_lock(self.archive):
                    self.fail("Second import acquired lock")

    def test_legacy_s3_etag_is_verified_without_reupload(self):
        info = pipeline.fingerprint(self.folder / "audio.m4b")
        key = FOLDER + "/audio.m4b"
        self.aws.objects[key] = {"ContentLength": info.size, "ETag": '"' + info.md5 + '"'}
        self.aws.ensure_file(self.folder / "audio.m4b", key, info)
        self.assertEqual(self.aws.uploads, [])

    def test_legacy_multipart_etag_is_verified_without_reupload(self):
        file = self.folder / "audio.m4b"
        file.write_bytes(b"a" * (pipeline.PART_SIZE + 1))
        info = pipeline.fingerprint(file)
        key = FOLDER + "/audio.m4b"
        self.aws.objects[key] = {"ContentLength": info.size, "ETag": '"' + info.multipart + '"'}
        self.aws.ensure_file(file, key, info)
        self.assertEqual(self.aws.uploads, [])

    def test_cache_reader_sees_committed_wal_data(self):
        create_cache(self.args.libation_db)
        with sqlite3.connect(self.args.libation_db) as writer:
            writer.execute("PRAGMA journal_mode=WAL")
            writer.execute("UPDATE Books SET Title = 'New WAL title'")
            writer.commit()
            self.assertEqual(cached_metadata(self.args.libation_db, ASIN)["title"], "New WAL title")

    def test_head_permission_failure_is_not_treated_as_missing(self):
        aws = pipeline.Aws("test", "test", "test")
        with patch.object(aws, "call", return_value=subprocess.CompletedProcess([], 1, "", "(403) Forbidden")):
            with self.assertRaises(RuntimeError):
                aws.head("key")

    def test_secret_failure_still_closes_firewall(self):
        with patch.dict(os.environ, {}, clear=True), patch.object(pipeline.subprocess, "run") as run:
            run.return_value = subprocess.CompletedProcess([], 0)
            with patch.object(self.aws, "json", side_effect=RuntimeError("secret failed")):
                with self.assertRaises(RuntimeError):
                    with pipeline.production_connection(self.aws):
                        self.fail("Should not enter")
            self.assertEqual([call.args[0][-1] for call in run.call_args_list], ["open", "close"])
            self.assertNotIn("DATABASE_URL", os.environ)

    def test_keyboard_interrupt_closes_firewall(self):
        with patch.dict(os.environ, {"DATABASE_URL": "test"}), patch.object(pipeline.subprocess, "run") as run:
            run.return_value = subprocess.CompletedProcess([], 0)
            with self.assertRaises(KeyboardInterrupt):
                with pipeline.production_connection(self.aws):
                    raise KeyboardInterrupt()
            self.assertEqual([call.args[0][-1] for call in run.call_args_list], ["open", "close"])


if __name__ == "__main__":
    unittest.main()
