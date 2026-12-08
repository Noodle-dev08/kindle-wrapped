"""Desktop stand-in for the Kindle's share server, for testing the phone page.

    python3 tools/dev_server.py [port]

Serves the same routes as wrapped/core/router.lua, from the repo:
  /                 web/index.html        (any ?k= token is accepted here)
  /app.js, /style.css, /cards.js           web/
  /fonts/<name>.ttf wrapped.koplugin/assets/fonts/
  /wrapped.json     tmp/web/wrapped.json  (make it with tools/make_json.lua)
  /cover/<key>.jpg  tmp/web/covers/<key>.jpg
Binds to 127.0.0.1 only. Developer tool; the Kindle runs share/server.lua.
"""
import http.server
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLUGIN = os.path.join(ROOT, "wrapped.koplugin")
TMP = os.path.join(ROOT, "tmp", "web")
MIME = {".html": "text/html; charset=utf-8", ".js": "application/javascript; charset=utf-8",
        ".css": "text/css; charset=utf-8", ".json": "application/json; charset=utf-8",
        ".ttf": "font/ttf", ".jpg": "image/jpeg"}


class Handler(http.server.BaseHTTPRequestHandler):
    def route(self, path):
        if path in ("/", "/index.html"):
            return os.path.join(PLUGIN, "web", "index.html")
        if path in ("/app.js", "/style.css", "/cards.js"):
            return os.path.join(PLUGIN, "web", path[1:])
        m = re.fullmatch(r"/fonts/([\w-]+\.ttf)", path)
        if m:
            return os.path.join(PLUGIN, "assets", "fonts", m.group(1))
        if path == "/wrapped.json":
            return os.path.join(TMP, "wrapped.json")
        m = re.fullmatch(r"/cover/([0-9a-f]{32})\.jpg", path)
        if m:
            return os.path.join(TMP, "covers", m.group(1) + ".jpg")
        return None

    def do_GET(self):
        path = self.path.split("?", 1)[0]
        file = self.route(path)
        if not file or not os.path.isfile(file):
            self.send_response(404)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        with open(file, "rb") as f:
            body = f.read()
        self.send_response(200)
        self.send_header("Content-Type", MIME.get(os.path.splitext(file)[1], "application/octet-stream"))
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"phone page: http://127.0.0.1:{port}/?k=dev")
    http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
