"""Serves serve/ the way GitHub serves releases, redirect included."""
import functools
import http.server
import sys
from pathlib import Path

folder = Path(sys.argv[1])
version = (folder / "expected.txt").read_text().split()[0]
LATEST = "/releases/latest/download/"


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith(LATEST):
            self.send_response(302)
            self.send_header("Location", f"/releases/download/v{version}/"
                             + self.path[len(LATEST):])
            self.end_headers()
        else:
            super().do_GET()


http.server.ThreadingHTTPServer(
    ("0.0.0.0", 8000), functools.partial(Handler, directory=str(folder))
).serve_forever()
