#!/usr/bin/env bash
# Runs the checks on exactly what is committed, in a fresh copy of the project, the way GitHub will see it.
#
# `bash scripts/check.sh` checks the working folder, which also holds unfinished work. That work can hide a mistake in
# what was committed (a file that only works with the unfinished changes next to it). This script checks the last commit
# alone, so a push that passes here passes on GitHub too.
#
#   bash scripts/check-clean.sh            static checks (what GitHub runs)
#   bash scripts/check-clean.sh --tests    also the tests (needs Roblox Studio, like scripts/test.sh)
set -euo pipefail
cd "$(dirname "$0")/.."
root="$(pwd)"

with_tests=false
for arg in "$@"; do
	case "$arg" in
	--tests) with_tests=true ;;
	*)
		echo "Unknown option: $arg" >&2
		exit 2
		;;
	esac
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/punchthemoff-clean.XXXXXX")"
copy="$tmp/copy"
cleanup() {
	git -C "$root" worktree remove --force "$copy" >/dev/null 2>&1 || true
	rm -rf "$tmp"
}
trap cleanup EXIT

echo "==> fresh copy of the last commit ($(git rev-parse --short HEAD))"
git worktree add --detach -q "$copy" HEAD

# Unfinished work is not part of this check, which is the point. Say so, so nobody wonders.
unfinished="$(git status --porcelain | wc -l | tr -d ' ')"
if [ "$unfinished" != "0" ]; then
	echo "    ($unfinished unfinished file(s) in the working folder are NOT part of this check)"
fi

cd "$copy"

# The packages are the same as in the working folder when the package lists have not changed, so they are copied instead
# of downloaded again. Otherwise they are installed fresh, like on GitHub.
same_packages=false
if [ -d "$root/Packages/_Index" ] && git -C "$root" diff --quiet HEAD -- wally.toml wally.lock; then
	same_packages=true
fi
if [ "$same_packages" = true ]; then
	echo "==> packages (copied)"
	rm -rf Packages ServerPackages DevPackages
	cp -R "$root/Packages" "$root/ServerPackages" "$root/DevPackages" .
else
	echo "==> packages (installing fresh, this takes a minute)"
	CI=1 bash scripts/setup.sh >/dev/null
fi

bash scripts/check.sh

if [ "$with_tests" = true ]; then
	echo "==> tests"
	bash scripts/test.sh
fi

echo "The last commit passes all checks on its own."
