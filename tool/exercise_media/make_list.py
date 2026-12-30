#!/usr/bin/env python3
"""Writes the app's exercises as documents to fill in: id, names, muscles and steps are there, the movement is not.

    tool/exercise_media/make_list.py            into build/exercises_to_describe/, 50 in a file

A document says "waiting for: a description" until someone writes the body, the equipment, the start and the end.
"""
import json, pathlib, sys

root = pathlib.Path(__file__).resolve().parents[2]
library = json.loads((root / "assets/library/library.json").read_text())
out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else root / "build/exercises_to_describe"
if out.exists() and any(out.glob("*.yaml")):
    sys.exit(f"{out} already has documents. Move them away first: this would write over them.")
# The app's own exercises name some muscles more loosely.
WORDS = {"middle back": "upper back", "abs": "abdominals"}
plain = lambda s: " ".join(str(s).split()).replace(" #", " no. ")


def document(e):
    main, helping = [], []
    if e.get("targets"):
        most = max(e["targets"].values())
        for m, w in sorted(e["targets"].items(), key=lambda x: -x[1]):
            (main if w >= min(most, 0.7) else helping).append(m.replace("_", " "))
    else:
        main = list(dict.fromkeys(WORDS.get(m, m) for m in e["primary"]))
        helping = [m for m in dict.fromkeys(WORDS.get(m, m) for m in e.get("secondary", [])) if m not in main]
    seen, others = {e["name"].lower()}, []
    for a in e.get("aliases", []) + ([e["source_name"]] if e.get("source_name") else []):
        a = plain(a)
        if a.lower() not in seen:
            seen.add(a.lower()); others.append(a)
    lines = ["---", f"id: {e['id']}", "waiting for: a description   # take this line out when the movement is written", f"name: {plain(e['name'])}"]
    if others: lines += ["other names:"] + [f"  - {a}" for a in others]
    lines += ["muscles:", f"  main: [{', '.join(main)}]"]
    if helping: lines += [f"  helping: [{', '.join(helping)}]"]
    lines += [f"# the app says: {e.get('source_equipment') or e['equipment']}", "body: ", "equipment: ", "start:", "end:"]
    if e.get("instructions"): lines += ["steps:"] + [f"  - {plain(s)}" for s in e["instructions"]]
    return "\n".join(lines) + "\n"


every = library["exercises"] + library["customs"]
out.mkdir(parents=True, exist_ok=True)
for i in range(0, len(every), 50):
    (out / f"{i // 50 + 1:02d}.yaml").write_text("\n".join(document(e) for e in every[i:i + 50]))
print(f"{len(every)} exercises in {len(list(out.glob('*.yaml')))} files: {out}")
