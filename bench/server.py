"""Serves the critter test page on this Mac only. Run `swift build` first."""
import json
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP = HERE.parent / ".build/debug/Critter"
DRAFTS, STATE = HERE / "drafts.json", HERE / "state.json"
PORT = 4417
HOSTS = {f"127.0.0.1:{PORT}", f"localhost:{PORT}"}
lock = threading.Lock()
built = (0.0, [])


def designs():
    """The artwork in the built app, read again after each build."""
    global built
    changed = APP.stat().st_mtime
    if changed != built[0]:
        out = subprocess.run([APP, "--designs"], capture_output=True, check=True, timeout=20).stdout
        built = (changed, json.loads(out))
    return built[1]


def state():
    return json.loads(STATE.read_text()) if STATE.exists() else {"messages": [], "done": {}}


def save(new):
    draft = STATE.with_suffix(".tmp")
    draft.write_text(json.dumps(new, indent=1))
    draft.replace(STATE)


def add(new, message):
    new["messages"].append({"id": len(new["messages"]) + 1, "at": time.time(), "seen": message["from"] == "claude", **message})


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.headers.get("Host") not in HOSTS:
            return self.answer(403, {})
        if self.path == "/":
            return self.answer(200, (HERE / "index.html").read_bytes(), "text/html; charset=utf-8")
        if self.path == "/data":
            with lock:
                drafts = json.loads(DRAFTS.read_text()) if DRAFTS.exists() else {}
                return self.answer(200, {"designs": designs(), "drafts": drafts, "page": (HERE / "index.html").stat().st_mtime, **state()})
        self.answer(404, {})

    def do_POST(self):
        # A page on another site can't send JSON here without asking first, and nothing answers it.
        if self.headers.get("Host") not in HOSTS or self.headers.get("Content-Type") != "application/json":
            return self.answer(403, {})
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        with lock:
            new = state()
            if self.path == "/say":
                add(new, {key: str(body.get(key, ""))[:4000] for key in ("from", "critter", "version", "text")})
            elif self.path == "/tick":
                critter, version = body["critter"], body.get("version")
                new["done"].pop(critter, None)
                if version:
                    new["done"][critter] = version
                add(new, {"from": "tick", "critter": critter, "version": version or "",
                          "text": "Happy with it" if version else "Not happy after all"})
            elif self.path == "/seen":
                for message in new["messages"]:
                    message["seen"] = message["seen"] or message["id"] <= body["upTo"]
            else:
                return self.answer(404, {})
            save(new)
        self.answer(200, {})

    def answer(self, status, body, kind="application/json"):
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


if __name__ == "__main__":
    print(f"http://127.0.0.1:{PORT}", flush=True)
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
