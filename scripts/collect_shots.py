"""Collecte locale, sur le runner de test uniquement, avant que Flutter désinstalle l’APK."""
import re
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

OUT = Path("apps/mobile/shots")
SIGNATURE = bytes.fromhex("89504e470d0a1a0a")


class Collector(BaseHTTPRequestHandler):
    def do_PUT(self):
        length = self.headers.get("Content-Length", "")
        if not length.isdecimal() or not 8 < int(length) <= 8 * 1024 * 1024:
            return self.send_error(413)
        self.connection.settimeout(15)
        data = self.rfile.read(int(length))
        if not re.fullmatch(r"/(?:[a-z][a-z0-9]{0,15}-)?[0-9]{2}[a-z]?-[a-z0-9-]{1,60}[.]png", self.path):
            return self.send_error(404)
        if not data.startswith(SIGNATURE) or len(data) != int(length):
            return self.send_error(400)
        (OUT / self.path[1:]).write_bytes(data)
        self.send_response(201)
        self.end_headers()


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    with HTTPServer(("127.0.0.1", 37658), Collector) as server:
        server.serve_forever()
