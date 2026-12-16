#!/usr/bin/env bash
# Builds the test place and runs the Jest-Lua suite in headless Roblox Studio via run-in-roblox.
set -euo pipefail
cd "$(dirname "$0")/.."

# On Windows, run-in-roblox finds Studio through a registry entry that Studio only rewrites when it starts. After Studio
# updates itself, that entry can still point at the deleted old version, and the tests fail with "cannot find the file".
# Point it at the newest installed Studio when that happens.
fix_studio_path() {
	command -v reg >/dev/null 2>&1 || return 0
	local key='HKCU\Software\Roblox\RobloxStudio'
	local current
	current="$(reg query "$key" //v ContentFolder 2>/dev/null | sed -n 's/.*ContentFolder[[:space:]]*REG_SZ[[:space:]]*//p' | tr -d '\r')"
	if [ -n "$current" ] && [ -d "$(cygpath -u "$current" 2>/dev/null || echo "$current")" ]; then
		return 0
	fi
	local newest
	newest="$(ls -td "$LOCALAPPDATA"/Roblox/Versions/version-*/RobloxStudioBeta.exe 2>/dev/null | head -1)"
	if [ -z "$newest" ]; then
		echo "Roblox Studio is not installed (no RobloxStudioBeta.exe under %LOCALAPPDATA%\Roblox\Versions)." >&2
		exit 1
	fi
	local content
	content="$(cygpath -w "$(dirname "$newest")")\content\\"
	echo "==> pointing run-in-roblox at the installed Studio: $content"
	reg add "$key" //v ContentFolder //t REG_SZ //d "$content" //f >/dev/null
}
fix_studio_path

mkdir -p build
rojo build test.project.json -o build/tests.rbxl
run-in-roblox --place build/tests.rbxl --script tests/run.server.luau
