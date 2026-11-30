"""Read Libation's SQLite cache without changing its settings or library."""

from contextlib import closing
import sqlite3


def cached_metadata(database, asin):
    if not database.is_file():
        raise ValueError(f"Missing metadata sidecar and Libation database: {database}")
    # A read transaction gives all queries one consistent view, including WAL data.
    # Do not use immutable=1: Libation may still be open.
    with closing(sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True)) as conn:
        conn.row_factory = sqlite3.Row
        conn.execute("BEGIN")
        row = conn.execute(
            'SELECT b.*, u.BookStatus FROM Books b JOIN UserDefinedItem u USING(BookId) '
            'WHERE AudibleProductId = ?', (asin,)
        ).fetchone()
        if row is None:
            raise ValueError(f"No cached Libation record for {asin}")
        if row["BookStatus"] != 1:
            raise ValueError(f"Libation has not marked {asin} downloaded; try again later")
        people = conn.execute(
            'SELECT c.Name, c.AudibleContributorId, bc.Role FROM BookContributor bc '
            'JOIN Contributors c USING(ContributorId) WHERE bc.BookId = ? '
            'ORDER BY bc.Role, bc."Order"', (row["BookId"],)
        ).fetchall()

        def contributors(role):
            return [
                {"name": p["Name"], **({"asin": p["AudibleContributorId"]}
                                       if p["AudibleContributorId"] else {})}
                for p in people if p["Role"] == role
            ]

        series = conn.execute(
            'SELECT s.Name, s.AudibleSeriesId, sb."Order" FROM SeriesBook sb '
            'JOIN Series s USING(SeriesId) WHERE sb.BookId = ? ORDER BY sb.SeriesId',
            (row["BookId"],)
        ).fetchall()
        ladders = []
        for ladder_id, in conn.execute(
            'SELECT CategoryLadderId FROM BookCategory WHERE BookId = ? '
            'ORDER BY CategoryLadderId', (row["BookId"],)
        ):
            categories = conn.execute(
                'SELECT c.AudibleCategoryId, c.Name FROM CategoryCategoryLadder j '
                'JOIN Categories c ON c.CategoryId = j._categoriesCategoryId '
                'WHERE j._categoryLaddersCategoryLadderId = ? ORDER BY j.rowid',
                (ladder_id,)
            ).fetchall()
            if categories:
                ladders.append({"root": "Genres", "ladder": [
                    {"id": c["AudibleCategoryId"], "name": c["Name"]} for c in categories
                ]})
        return {
            "asin": asin,
            "title": row["Title"],
            "subtitle": row["Subtitle"],
            "authors": contributors(1),
            "narrators": contributors(2),
            "publisher": ", ".join(p["Name"] for p in people if p["Role"] == 3),
            "publisher_summary": row["Description"],
            "runtime_length_min": row["LengthInMinutes"],
            "release_date": row["DatePublished"],
            "series": [{
                "title": s["Name"],
                **({"asin": s["AudibleSeriesId"]} if s["AudibleSeriesId"] else {}),
                **({"sequence": s["Order"]} if s["Order"] else {}),
            } for s in series],
            "category_ladders": ladders,
            "bookvault_metadata_source": "Libation SQLite cache",
        }
