#!/usr/bin/env bash
#
# Install the Laurea packages as local Typst packages (@local).
#
# Supports Linux and macOS. Running the script again re-copies the current
# files into the package directories, so it also serves as an update.
# The report package needs the thesis package, so `report` installs both.
#
# Usage:
#   bash scripts/install.sh [PACKAGE..]            # install or update (default: all)
#   bash scripts/install.sh --where [PACKAGE..]    # print the install paths and exit
#   bash scripts/install.sh --uninstall [PACKAGE..]
#   bash scripts/install.sh --prefix DIR           # override the data directory (testing)
#
# PACKAGE is `thesis` or `report`, the directory names under packages/.
#
set -euo pipefail

NAMESPACE="local"
UNINSTALL=0
WHERE=0
DATA_DIR=""
SELECTED=()

usage() {
  sed -n '2,17p' "$0"
  exit "${1:-0}"
}

# Resolve the real location of this script (following symlinks).
SCRIPT_SRC="${BASH_SOURCE[0]}"
while [ -L "$SCRIPT_SRC" ]; do
  SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SRC")" && pwd)"
  SCRIPT_SRC="$(readlink "$SCRIPT_SRC")"
  case "$SCRIPT_SRC" in
    /*) ;;
    *) SCRIPT_SRC="$SCRIPT_DIR/$SCRIPT_SRC" ;;
  esac
done
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_SRC")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --where) WHERE=1 ;;
    --uninstall) UNINSTALL=1 ;;
    --prefix)
      [ "$#" -ge 2 ] || { echo "error: --prefix requires a directory" >&2; usage 1; }
      DATA_DIR="$2"
      shift
      ;;
    -h | --help) usage ;;
    -*) echo "error: unknown option: $1" >&2; usage 1 ;;
    *)
      [ -f "$REPO_ROOT/packages/$1/typst.toml" ] || { echo "error: unknown package: $1 (expected thesis or report)" >&2; exit 1; }
      SELECTED+=("$1")
      ;;
  esac
  shift
done

# Default to every package; the report needs the thesis, so add it first.
[ "${#SELECTED[@]}" -gt 0 ] || SELECTED=(thesis report)
if [ "$UNINSTALL" -eq 0 ] && [[ " ${SELECTED[*]} " == *" report "* ]] && [[ " ${SELECTED[*]} " != *" thesis "* ]]; then
  SELECTED=(thesis "${SELECTED[@]}")
fi

if [ -z "$DATA_DIR" ]; then
  case "$(uname -s)" in
    Darwin) DATA_DIR="$HOME/Library/Application Support" ;;
    Linux) DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}" ;;
    *)
      echo "error: unsupported platform: $(uname -s) (only Linux and macOS are supported)" >&2
      exit 1
      ;;
  esac
fi
PACKAGES_DIR="$DATA_DIR/typst/packages"

toml_field() { sed -n "s/^$1 *= *\"\\([^\"]*\\)\".*/\\1/p" "$2" | head -n 1; }

# Every Laurea package this repo ships, for rewriting imports to @local.
ALL_NAMES=()
for manifest in "$REPO_ROOT"/packages/*/typst.toml; do
  ALL_NAMES+=("$(toml_field name "$manifest")")
done

for pkg in "${SELECTED[@]}"; do
  PKG_DIR="$REPO_ROOT/packages/$pkg"
  NAME="$(toml_field name "$PKG_DIR/typst.toml")"
  VERSION="$(toml_field version "$PKG_DIR/typst.toml")"
  [ -n "$NAME" ] && [ -n "$VERSION" ] || { echo "error: could not read name/version from $PKG_DIR/typst.toml" >&2; exit 1; }
  VERSION_DIR="$PACKAGES_DIR/$NAMESPACE/$NAME/$VERSION"

  # Refuse to touch anything outside the typst packages tree.
  case "$VERSION_DIR" in
    "$PACKAGES_DIR"/"$NAMESPACE"/laurea-*-unofficial/*) ;;
    *)
      echo "error: refusing to operate on $VERSION_DIR (outside the typst packages tree)" >&2
      exit 1
      ;;
  esac

  if [ "$WHERE" -eq 1 ]; then
    echo "$VERSION_DIR"
    continue
  fi

  if [ "$UNINSTALL" -eq 1 ]; then
    if [ -e "$VERSION_DIR" ]; then
      rm -rf "$VERSION_DIR"
      echo "Removed $VERSION_DIR"
    else
      echo "Nothing installed at $VERSION_DIR"
    fi
    continue
  fi

  rm -rf "$VERSION_DIR"
  mkdir -p "$VERSION_DIR"
  for entry in typst.toml src template LICENSE README.md thumbnail.png; do
    [ -e "$PKG_DIR/$entry" ] && cp -R "$PKG_DIR/$entry" "$VERSION_DIR/"
  done

  # The sources and starters import @preview, which only resolves once the
  # packages are on Typst Universe. Point every Laurea import at @local.
  # Versions are kept as written: the repo pins them to the current ones.
  for f in "$VERSION_DIR"/src/*.typ "$VERSION_DIR"/template/*.typ; do
    [ -e "$f" ] || continue
    for n in "${ALL_NAMES[@]}"; do
      sed -E -i.bak "s#@preview/${n}:#@local/${n}:#g" "$f"
      rm -f "$f.bak"
    done
  done

  echo "Installed $NAME $VERSION to $VERSION_DIR"
  echo "  typst init @local/$NAME:$VERSION my-project"
done

if [ "$WHERE" -eq 0 ] && [ "$UNINSTALL" -eq 0 ] && ! command -v typst >/dev/null 2>&1; then
  echo "warning: 'typst' was not found on PATH — install it from https://typst.app" >&2
fi
