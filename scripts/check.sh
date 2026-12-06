#!/usr/bin/env bash
#
# Check that the package builds the way a user gets it.
#
#   1. Every starter in template/ imports the version in typst.toml.
#   2. scripts/install.sh installs the package (into a temporary directory).
#   3. `typst init` scaffolds a project from the installed package, and every
#      starter in it compiles.
#   4. Any example-*.typ at the repository root compiles.
#
# CI runs this on every push and pull request, and before a release.
#
# Usage:
#   bash scripts/check.sh
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

NAME="$(sed -n 's/^name *= *"\([^"]*\)".*/\1/p' typst.toml | head -n 1)"
VERSION="$(sed -n 's/^version *= *"\([^"]*\)".*/\1/p' typst.toml | head -n 1)"
[ -n "$NAME" ] && [ -n "$VERSION" ] || { echo "error: could not read name/version from typst.toml" >&2; exit 1; }
echo "Checking $NAME $VERSION with $(typst --version)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# 1. Starters import this version.
stale=$(grep -nE "@(local|preview)/${NAME}:[0-9]+\.[0-9]+\.[0-9]+" template/*.typ | grep -v "${NAME}:${VERSION}\"" || true)
if [ -n "$stale" ]; then
  echo "error: starters import another version than ${VERSION}:" >&2
  echo "$stale" >&2
  exit 1
fi
echo "ok: starters import ${VERSION}"

# 2. Install into a throwaway data directory.
bash scripts/install.sh --prefix "$WORK/data" >/dev/null
PKG_PATH="$WORK/data/typst/packages"
echo "ok: install.sh"

# 3. Scaffold like a user would, then compile every starter.
typst init --package-path "$PKG_PATH" "@local/${NAME}:${VERSION}" "$WORK/project" >/dev/null
for f in "$WORK"/project/*.typ; do
  typst compile --package-path "$PKG_PATH" --root "$WORK/project" "$f" "$WORK/$(basename "$f" .typ).pdf"
  echo "ok: starter $(basename "$f")"
done

# 4. Examples at the repository root import src/ directly.
for f in example-*.typ; do
  [ -e "$f" ] || continue
  typst compile "$f" "$WORK/$(basename "$f" .typ).pdf"
  echo "ok: example $f"
done

echo "All checks passed."
