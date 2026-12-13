"""A stub site for the link check tests: serves the working directory, except that /slow never
answers in time (it sleeps 20 s). Prints the port it listens on, like python3 -m http.server."""
import http.server
import time


class Handler(http.server.SimpleHTTPRequestHandler):
    def _stall(self):
        if self.path.startswith("/slow"):
            time.sleep(20)

    def do_GET(self):
        self._stall()
        super().do_GET()

    def do_HEAD(self):
        self._stall()
        super().do_HEAD()

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    http.server.test(HandlerClass=Handler, ServerClass=http.server.ThreadingHTTPServer, port=0, bind="127.0.0.1")
