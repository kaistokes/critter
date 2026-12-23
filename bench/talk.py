"""The other end of the test page's chat box.

talk.py wait                    prints what was said or ticked, once it goes quiet
talk.py reply <critter> <text>  answers on the page
"""
import json
import sys
import time
import urllib.request

URL = "http://127.0.0.1:4417"
QUIET = 6


def post(path, body):
    request = urllib.request.Request(URL + path, json.dumps(body).encode(), {"Content-Type": "application/json"})
    urllib.request.urlopen(request, timeout=10)


def unseen():
    messages = json.load(urllib.request.urlopen(URL + "/data", timeout=30))["messages"]
    return [m for m in messages if not m["seen"]]


if sys.argv[1] == "reply":
    post("/say", {"from": "claude", "critter": sys.argv[2], "text": sys.argv[3]})
else:
    while not (new := unseen()) or time.time() - new[-1]["at"] < QUIET:
        time.sleep(1)
    post("/seen", {"upTo": new[-1]["id"]})
    for m in new:
        print(f"[{m['critter']} {m['version']}] {m['from']}: {m['text']}")
