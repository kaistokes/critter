"""Checks that every draft fits the grid and has all its paints."""
import json
from pathlib import Path

for critter, drafts in json.loads((Path(__file__).resolve().parent / "drafts.json").read_text()).items():
    for d in drafts:
        poses = {"body": d["body"], "waiting": d["waiting"], "asleep": d["asleep"]}
        poses |= {f"act {i}": step["rows"] for i, step in enumerate(d.get("act", []))}
        for pose, rows in d.get("peek", {}).items():
            assert len(rows) == 17 and all(len(r) <= 20 and set(r) - {"."} <= set(d["paints"]) for r in rows), (critter, d["label"], "peek", pose)
        for pose, body in poses.items():
            # Only the body walks. Every other pose stands still.
            for legs in [[]] if pose == "asleep" else d["legs"] if pose == "body" else d["legs"][:1]:
                rows = body + legs
                assert len(rows) <= 17, (critter, d["label"], pose, len(rows))
                for row in rows:
                    assert len(row) <= 20 and set(row) - {"."} <= set(d["paints"]), (critter, d["label"], pose, row, len(row))
print("drafts fit")
