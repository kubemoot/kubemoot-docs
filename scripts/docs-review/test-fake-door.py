#!/usr/bin/env python3
# A fake Moot door for scripts/docs-review/*.test.sh. It serves the three routes the review uses and
# reads its behavior from files in its working directory, so a test changes it without a restart:
#   token        the bearer token it accepts (default "test-token"); any other caller gets 401
#   ready        "true" (default), "false", "absent" (the crew is not listed) or "500" (the list fails)
#   mode         "answer" (default), "garbage" (unreadable events and no answer), "empty" (done, no
#                synthesis) or "error" (an error event)
#   garbage-for  a text: a question that holds it gets the garbage mode whatever "mode" says
# Every request is appended to requests.log as "METHOD PATH auth=ok|bad page=<the Page: line>".
import http.server
import json
import os
import uuid

questions = {}


def read(name, default):
    try:
        with open(name, encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return default


class Door(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def authed(self):
        return self.headers.get("Authorization") == "Bearer " + read("token", "test-token")

    def record(self, page=""):
        with open("requests.log", "a", encoding="utf-8") as f:
            f.write("%s %s auth=%s page=%s\n" % (self.command, self.path.split("?")[0], "ok" if self.authed() else "bad", page))

    def send(self, code, body, kind="application/json"):
        data = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        self.record()
        if not self.authed():
            return self.send(401, '{"error":"unauthorized"}')
        if self.path == "/api/v1/crews":
            return self.crews()
        if self.path.endswith("/stream") or "/stream?" in self.path:
            return self.stream()
        return self.send(404, '{"error":"not found"}')

    def crews(self):
        state = read("ready", "true")
        if state == "500":
            return self.send(500, '{"error":"boom"}')
        crews = [] if state == "absent" else [{"name": "docs-review", "ready": state == "true", "phase": "Running"}]
        return self.send(200, json.dumps({"crews": crews}))

    def stream(self):
        conversation = self.path.split("/")[-2]
        question = questions.get(conversation, "")
        mode = "garbage" if read("garbage-for", "\x00") in question else read("mode", "answer")
        events = {
            "answer": [{"type": "synthesis", "content": "Found one passage: quote and a plain rewrite."}, {"type": "done", "outcome": "answered"}],
            "empty": [{"type": "done", "outcome": "answered"}],
            "error": [{"type": "error", "content": "no model"}],
            "garbage": [],
        }[mode]
        body = "".join("data: " + json.dumps(e) + "\n\n" for e in events)
        if mode == "garbage":
            body = "data: <<not json>>\n\ndata: {\"type\": \"synthesis\"}\n\ndata: {\"type\": \"done\"}\n\n"
        self.send(200, body, "text/event-stream")

    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        message = json.loads(self.rfile.read(length) or b"{}").get("message", "")
        page = next((line for line in message.splitlines() if line.startswith(("Page: ", "List: "))), "")
        self.record(page)
        if not self.authed():
            return self.send(401, '{"error":"unauthorized"}')
        conversation = str(uuid.uuid4())
        questions[conversation] = message
        return self.send(200, json.dumps({"conversationId": conversation, "requestedAt": "2026-12-18T10:00:00.5Z"}))


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Door)
print("fake door on port %d" % server.server_address[1], flush=True)
server.serve_forever()
