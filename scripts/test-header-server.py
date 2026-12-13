"""A stub site for the header checks: serves the working directory and answers every response
(the 404 page included) with the security headers its mode asks for. Prints the port it listens
on, like python3 -m http.server. HEADER_MODE: full, none, or nocsp-frame (a CSP without frame-ancestors)."""
import http.server
import os

# The image source holds ": " twice ("data: https://"), as the site's own policy does.
CSP = "default-src 'self'; img-src 'self' data: https://badges.example.org; frame-ancestors 'none'"
HEADERS = {
    "full": {
        "Content-Security-Policy": CSP,
        "X-Content-Type-Options": "nosniff",
        "Referrer-Policy": "strict-origin-when-cross-origin",
        "Permissions-Policy": "geolocation=()",
    },
    "none": {},
}
HEADERS["nocsp-frame"] = dict(HEADERS["full"], **{"Content-Security-Policy": "default-src 'self'"})


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        for name, value in HEADERS[os.environ.get("HEADER_MODE", "full")].items():
            self.send_header(name, value)
        super().end_headers()

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    http.server.test(HandlerClass=Handler, port=0, bind="127.0.0.1")
