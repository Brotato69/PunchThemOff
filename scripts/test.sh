#!/usr/bin/env bash
# Builds the test place and runs the Jest-Lua suite in headless Roblox Studio via run-in-roblox.
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build
rojo build test.project.json -o build/tests.rbxl
run-in-roblox --place build/tests.rbxl --script tests/run.server.luau
