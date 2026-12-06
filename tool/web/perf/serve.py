"""perf_main.dart の画像を配る (D-826)。1 つ目のポートは CORS あり、2 つ目は CORS なし(Flutter Web は <img> に落ちる)。

  python3 tool/web/perf/serve.py <置き場> 9301 9302
"""

import functools
import sys
import threading
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer


class Cors(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Cache-Control", "max-age=3600")
        super().end_headers()

    def log_message(self, *args):
        pass


class NoCors(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "max-age=3600")
        super().end_headers()

    def log_message(self, *args):
        pass


def main(root, cors_port, plain_port):
    servers = [
        ThreadingHTTPServer(("127.0.0.1", int(cors_port)), functools.partial(Cors, directory=root)),
        ThreadingHTTPServer(("127.0.0.1", int(plain_port)), functools.partial(NoCors, directory=root)),
    ]
    for s in servers[1:]:
        threading.Thread(target=s.serve_forever, daemon=True).start()
    servers[0].serve_forever()


if __name__ == "__main__":
    main(*sys.argv[1:4])
