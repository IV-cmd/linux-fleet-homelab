"""Demo app for the k3s cluster: /hello says which pod served you, /healthz is for probes."""
import os
from http.server import BaseHTTPRequestHandler, HTTPServer

HOSTNAME = os.environ.get("HOSTNAME", "unknown")


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/healthz":
            body, status = b"ok\n", 200
        elif self.path == "/hello":
            body, status = f"hello from {HOSTNAME}\n".encode(), 200
        else:
            body, status = b"not found\n", 404
        self.send_response(status)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


HTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
