#!/usr/bin/env bash
# Installs the toolchain and packages, then regenerates the sourcemap and package type stubs.
# (Taken from Bombastic. The UI preview tool `rhr` is left out until the game has UI, in stage 6.)
set -euo pipefail
cd "$(dirname "$0")/.."

# Before every push, check that the last commit passes on its own (see scripts/check-clean.sh and .githooks/pre-push).
if [ -z "${CI:-}" ] && git rev-parse --git-dir >/dev/null 2>&1; then
	git config core.hooksPath .githooks
fi

if [ -n "${CI:-}" ]; then
	rokit install --no-trust-check
else
	rokit install
fi

# Wally link files can't be regenerated in place, so start from clean package folders.
rm -rf Packages ServerPackages DevPackages
wally install

# `wally install` deletes empty package folders, but the Rojo projects reference all three.
mkdir -p Packages ServerPackages DevPackages

rojo sourcemap default.project.json -o sourcemap.json

folders=()
for dir in Packages ServerPackages DevPackages; do
	if compgen -G "$dir/*.lua" >/dev/null; then
		folders+=("$dir")
	fi
done
if [ "${#folders[@]}" -gt 0 ]; then
	wally-package-types --sourcemap sourcemap.json "${folders[@]}"
fi

touch Packages/.gitkeep ServerPackages/.gitkeep DevPackages/.gitkeep
