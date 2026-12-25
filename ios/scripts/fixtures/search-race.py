"""Local simulator fixture for reproducing out-of-order search responses.

Start with python3 ios/scripts/fixtures/search-race.py and build Debug with
API_BASE_URL=http://127.0.0.1:48716. Search "older" (holds page 1) or "paged"
(returns page 1, holds page 2), then clear and submit "newer". Once the newer
result appears, release the held response with curl -X POST to
http://127.0.0.1:48716/release/older or /release/paged. Restart to repeat.
"""

import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Event
from urllib.parse import parse_qs, urlsplit
from uuid import NAMESPACE_URL, uuid5

pending = {query: Event() for query in ("older", "paged", "clear")}
retry_failed = Event()
released = {query: Event() for query in pending}


class Fixture(BaseHTTPRequestHandler):
    def reply(self, body, status=200):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass  # Editing the field cancels an in-flight URLSession request.

    def do_POST(self):
        key = self.path.removeprefix("/release/")
        if key in released:
            released[key].set()
            return self.reply({"released": key})
        self.reply({}, 404)

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path.startswith("/pending/"):
            key = url.path.removeprefix("/pending/")
            return self.reply({"pending": key in pending and pending[key].is_set()})
        if url.path == "/api/search/suggestions":
            query = parse_qs(url.query).get("q", [""])[0]
            book = {"id": str(uuid5(NAMESPACE_URL, query)), "title": f"{query.title()} suggestion", "coverUrl": ""}
            return self.reply({"books": [book], "authors": [], "narrators": []})
        if url.path != "/api/search":
            return self.reply({}, 404)

        params = parse_qs(url.query)
        query = params.get("q", [""])[0]
        page = int(params.get("page", ["1"])[0])
        if (query, page) in (("older", 1), ("paged", 2), ("clear", 1)):
            pending[query].set()
            print(f"Holding {query!r} page {page}", flush=True)
            if not released[query].wait(90):
                return self.reply({"error": "fixture timed out"}, 504)
        if (query, page) == ("retry", 2) and not retry_failed.is_set():
            retry_failed.set()
            return self.reply({"error": "Retry this page"}, 503)
        title = f"{query.title()} result {page}"
        book = {"id": str(uuid5(NAMESPACE_URL, title)), "asin": f"TEST-{query}-{page}",
                "title": title, "authors": []}
        pages = 2 if query in ("paged", "retry") else 1
        self.reply({"results": [book], "pagination": {"page": page, "limit": 1, "total": pages, "pages": pages}})


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 48716), Fixture).serve_forever()
