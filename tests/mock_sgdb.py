"""A tiny stand-in for the SteamGridDB API, for testing cover art offline.

    python tests/mock_sgdb.py 8765

Speaks the same endpoints the launcher uses:
    GET /api/v2/search/autocomplete/<name>   needs "Authorization: Bearer testkey"
    GET /api/v2/grids/game/<id>?...           needs the key too
    GET /img/<file>.png                       the art itself, no key

Known games:
    "Hollow Knight"  -> id 1, has 600x900 art
    "Celeste"        -> id 2, only has art in another size (tests the fallback)
    "No Art Game"    -> id 3, exists but has no grids at all
    anything else    -> not found
Every request is logged to stdout so the test can check what was asked.
"""

import json
import struct
import sys
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlparse, parse_qs

API_KEY = "testkey"
GAMES = {"hollow knight": (1, "Hollow Knight"), "celeste": (2, "Celeste"), "no art game": (3, "No Art Game")}


def make_png(width: int, height: int, rgb: tuple) -> bytes:
    """A solid-colour PNG, built by hand so the mock needs no libraries."""
    raw = b"".join(b"\x00" + bytes(rgb) * width for _ in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")


IMAGES = {"1.png": make_png(60, 90, (200, 40, 40)), "2.png": make_png(92, 43, (40, 160, 220))}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        print("REQ", self.path, "AUTH" if self.headers.get("Authorization") == f"Bearer {API_KEY}" else "NOAUTH", flush=True)

    def send_json(self, code: int, payload: dict) -> None:
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        url = urlparse(self.path)
        parts = url.path.strip("/").split("/")

        if parts[0] == "img" and len(parts) == 2 and parts[1] in IMAGES:
            body = IMAGES[parts[1]]
            self.send_response(200)
            self.send_header("Content-Type", "image/png")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return

        if self.headers.get("Authorization") != f"Bearer {API_KEY}":
            self.send_json(401, {"success": False, "errors": ["Unauthorized"]})
            return

        base = f"http://{self.headers.get('Host')}"
        if parts[:4] == ["api", "v2", "search", "autocomplete"] and len(parts) == 5:
            name = unquote(parts[4]).lower()
            if name in GAMES:
                game_id, title = GAMES[name]
                self.send_json(200, {"success": True, "data": [{"id": game_id, "name": title, "types": ["steam"]}]})
            else:
                self.send_json(200, {"success": True, "data": []})
            return

        if parts[:4] == ["api", "v2", "grids", "game"] and len(parts) == 5:
            game_id = int(parts[4])
            wants_600x900 = "600x900" in parse_qs(url.query).get("dimensions", [""])[0]
            grids = []
            if game_id == 1:
                grids = [{"id": 11, "url": f"{base}/img/1.png", "width": 600, "height": 900}]
            elif game_id == 2 and not wants_600x900:
                grids = [{"id": 22, "url": f"{base}/img/2.png", "width": 920, "height": 430}]
            if game_id == 3:
                self.send_json(404, {"success": False, "errors": ["No grids"]})
            else:
                self.send_json(200, {"success": True, "data": grids})
            return

        self.send_json(404, {"success": False, "errors": ["Not found"]})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"mock SteamGridDB on http://127.0.0.1:{port}/api/v2", flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
