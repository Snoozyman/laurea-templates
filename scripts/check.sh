#!/usr/bin/env bash
#
# Check that every package builds the way a user gets it.
#
#   1. Each package's starters import its own version from typst.toml, and
#      every import of another Laurea package names that package's version.
#   2. With the packages placed in a throwaway @preview cache (as Typst
#      Universe will serve them), `typst init` scaffolds each starter and it
#      compiles. No network: --package-cache-path holds everything needed.
#   3. scripts/install.sh installs every package to @local, and the @local
#      starters compile too.
#
# CI runs this on every push and pull request, and before a release.
#
# Usage:
#   bash scripts/check.sh
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"
echo "Checking with $(typst --version)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

toml_field() { sed -n "s/^$1 *= *\"\\([^\"]*\\)\".*/\\1/p" "$2" | head -n 1; }

declare -A VERSIONS
PKGS=()
for manifest in packages/*/typst.toml; do
  pkg="$(basename "$(dirname "$manifest")")"
  PKGS+=("$pkg")
  VERSIONS["$(toml_field name "$manifest")"]="$(toml_field version "$manifest")"
done

# 1. Imports of Laurea packages name the versions in the manifests.
for name in "${!VERSIONS[@]}"; do
  stale=$(grep -rnE "@(local|preview)/${name}:[0-9]+\.[0-9]+\.[0-9]+" packages --include='*.typ' | grep -v "${name}:${VERSIONS[$name]}\"" || true)
  if [ -n "$stale" ]; then
    echo "error: imports of ${name} that aren't ${VERSIONS[$name]}:" >&2
    echo "$stale" >&2
    exit 1
  fi
done
echo "ok: imports match the manifests"

# 2. Serve the packages as @preview from a local cache, then scaffold and compile.
CACHE="$WORK/cache"
for pkg in "${PKGS[@]}"; do
  name="$(toml_field name "packages/$pkg/typst.toml")"
  dest="$CACHE/preview/$name/${VERSIONS[$name]}"
  mkdir -p "$dest"
  cp -R "packages/$pkg/." "$dest/"
done
for pkg in "${PKGS[@]}"; do
  name="$(toml_field name "packages/$pkg/typst.toml")"
  proj="$WORK/preview-$pkg"
  out=$(typst init --package-cache-path "$CACHE" "@preview/$name:${VERSIONS[$name]}" "$proj" 2>&1) || { echo "$out" >&2; exit 1; }
  for f in "$proj"/*.typ; do
    typst compile --package-cache-path "$CACHE" --root "$proj" "$f" "$WORK/preview-$pkg-$(basename "$f" .typ).pdf"
    echo "ok: @preview/$name starter $(basename "$f")"
  done

  # The README's overrides: a logo and a citation style from the user's project.
  cp "packages/thesis/src/laurea-logo.png" "$proj/my-logo.png"
  cp "packages/thesis/src/laurea-harvard.csl" "$proj/my-style.csl"
  sed -E 's#^(\#show: [a-z-]+\.with\()$#\1\n  logo-path: image("my-logo.png"),\n  csl-style: read("my-style.csl", encoding: none),#' \
    "$proj/main.typ" > "$proj/overrides.typ"
  grep -q 'my-style.csl' "$proj/overrides.typ" || { echo "error: could not add overrides to $proj/main.typ" >&2; exit 1; }
  typst compile --package-cache-path "$CACHE" --root "$proj" "$proj/overrides.typ" "$WORK/preview-$pkg-overrides.pdf"
  echo "ok: @preview/$name with your own logo and citation style"
done

# 3. Install to @local and compile the scaffolded starters.
bash scripts/install.sh --prefix "$WORK/data" >/dev/null
PKG_PATH="$WORK/data/typst/packages"
echo "ok: install.sh"
for pkg in "${PKGS[@]}"; do
  name="$(toml_field name "packages/$pkg/typst.toml")"
  proj="$WORK/local-$pkg"
  # An empty cache: a @preview import left behind would fail here.
  out=$(typst init --package-path "$PKG_PATH" --package-cache-path "$WORK/empty" "@local/$name:${VERSIONS[$name]}" "$proj" 2>&1) || { echo "$out" >&2; exit 1; }
  for f in "$proj"/*.typ; do
    typst compile --package-path "$PKG_PATH" --package-cache-path "$WORK/empty" --root "$proj" "$f" "$WORK/local-$pkg-$(basename "$f" .typ).pdf"
    echo "ok: @local/$name starter $(basename "$f")"
  done
done

echo "All checks passed."
