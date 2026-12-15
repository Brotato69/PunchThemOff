#!/usr/bin/env bash
# Saves a copy of the arena into preview/ArenaPreview.model.json, so it can be seen in Studio while editing (the real
# arena is built by the game when it starts, and replaces the copy). Re-run after changing Config.arena or the arena's
# look. Needs Roblox Studio installed, like scripts/test.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build preview
rojo build scripts/preview/preview.project.json -o build/preview.rbxl
run-in-roblox --place build/preview.rbxl --script scripts/preview/generate.server.luau >build/preview.log
python -I - build/preview.log preview/ArenaPreview.model.json <<'PY'
import json, sys
for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
    marker = line.find("PREVIEW_JSON:")
    if marker != -1:
        tree = json.loads(line[marker + len("PREVIEW_JSON:"):].strip())
        tree.pop("name", None)

        # Luau writes an empty table as [], which Rojo reads as a list; leave empty ones out.
        def tidy(node):
            for key in ("properties", "children"):
                if not node.get(key):
                    node.pop(key, None)
            for child in node.get("children", []):
                tidy(child)

        tidy(tree)
        with open(sys.argv[2], "w", encoding="utf-8", newline="\n") as out:
            json.dump(tree, out, indent="\t")
            out.write("\n")
        print("Saved the arena preview to " + sys.argv[2])
        break
else:
    sys.exit("The preview was not printed; see build/preview.log")
PY
