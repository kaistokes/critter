"""Moves an approved draft into Design.swift: adopt.py <critter> <version> "<what it does when a chat is waiting>"

The page then shows it as version A, still ticked. Run `swift build` afterwards.
"""
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SWIFT, DRAFTS, STATE = HERE.parent / "Sources/Critter/Design.swift", HERE / "drafts.json", HERE / "state.json"

critter, label, does = sys.argv[1:]
drafts = json.loads(DRAFTS.read_text())
draft = next(d for d in drafts.pop(critter) if d["label"] == label)
source = SWIFT.read_text()
old = re.search(rf'    /// [^\n]*\n    static let {critter} = Design\(.*?(?=\n\n    /// )', source, re.S)
name = re.search(r'name: "([^"]+)"', old[0])[1] if old else draft["name"]


def rows(key):
    return f"        {key}: [\n" + "".join(f'            "{r.rstrip(".")}",\n' for r in draft[key]) + "        ],\n"


act = "".join(f'            Beat(hold: {b["hold"]}, body: [\n' + "".join(f'                "{r.rstrip(".")}",\n' for r in b["rows"]) + "            ]),\n" for b in draft.get("act", []))
act = act and f"        act: [\n{act}        ],\n"
paints = ", ".join(f'"{mark}": 0x{colour[1:]}' for mark, colour in draft["paints"].items())
legs = ",\n               ".join("[" + ", ".join(f'"{r.rstrip(".")}"' for r in step) + "]" for step in draft["legs"])
new = (f'    /// {does}\n    static let {critter} = Design(\n        id: "{critter}", name: "{name}",\n'
       f'        paints: [{paints}], accent: "{draft["accent"]}",{" leans: true," if draft.get("leans") else ""}{f" pace: {draft["pace"]}," if draft.get("pace") else ""}\n' + rows("body") + rows("waiting") + act + rows("asleep") + f"        legs: [{legs}])")
if old:
    source = source.replace(old[0], new)
else:
    # A new critter goes after the last one, and at the end of the menu.
    source = source.replace("\n\n    /// Each cell drawn", f"\n\n{new}\n\n    /// Each cell drawn")
    source = re.sub(r"(static let all\b[^\n]*)\]", rf"\1, .{critter}]", source, count=1)
SWIFT.write_text(source)
DRAFTS.write_text(json.dumps(drafts, indent=1))
state = json.loads(STATE.read_text())
if critter in state["done"]:
    state["done"][critter] = "A"
    STATE.write_text(json.dumps(state, indent=1))
