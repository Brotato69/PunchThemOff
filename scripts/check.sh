#!/usr/bin/env bash
# Runs every static check. Exits non-zero on the first failure.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> stylua"
stylua --check src tests

echo "==> selene"
selene src tests

echo "==> rojo build"
mkdir -p build
rojo build default.project.json -o build/game.rbxl
rojo build test.project.json -o build/tests.rbxl
# The version of the game that goes live: no tests, no UI previews and no test arenas (*.sim) inside it.
rojo build prod.project.json -o build/prod.rbxl
rojo sourcemap prod.project.json -o build/prod-sourcemap.json
if grep -qE '"name":"[^"]*\.(spec|story|sim)"' build/prod-sourcemap.json || grep -q '"DevPackages"' build/prod-sourcemap.json; then
	echo "prod.project.json still contains tests, UI previews, test arenas or DevPackages" >&2
	exit 1
fi

echo "==> luau-lsp analyze"
defs=build/globalTypes.d.luau
if [ ! -f "$defs" ]; then
	curl -fsSL -o "$defs" "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau"
fi
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --sourcemap=sourcemap.json --definitions="$defs" --base-luaurc=.luaurc src tests

echo "All checks passed."
