#!/usr/bin/env bash
set -euo pipefail

PINNED_COMMIT="3ac3d4bdf862c7b5399b4fba4df5689f5c38609a"
REPO_URL="https://github.com/ungive/mediaremote-adapter.git"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGET_DIR="$REPO_ROOT/Resources/mediaremote-adapter"

die() {
  echo "error: $*" >&2
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "$1 is required but not installed."
}

if ! command -v cmake >/dev/null 2>&1; then
  die "cmake is required. Install it with: brew install cmake"
fi

require_cmd git
require_cmd perl

TMPDIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMPDIR"
}
trap cleanup EXIT

WORKTREE="$TMPDIR/mediaremote-adapter"

echo "==> Cloning mediaremote-adapter from upstream"
git clone "$REPO_URL" "$WORKTREE"

echo "==> Checking out pinned commit $PINNED_COMMIT"
git -C "$WORKTREE" checkout "$PINNED_COMMIT" >/dev/null 2>&1 || die "failed to checkout $PINNED_COMMIT"

echo "==> Building MediaRemoteAdapter.framework with CMake"
mkdir -p "$WORKTREE/build"
(cd "$WORKTREE/build" && cmake .. && cmake --build .)

echo "==> Installing vendored adapter into the repository"
mkdir -p "$TARGET_DIR"
cp "$WORKTREE/bin/mediaremote-adapter.pl" "$TARGET_DIR/mediaremote-adapter.pl"
cp "$WORKTREE/LICENSE" "$TARGET_DIR/LICENSE"

if [[ ! -d "$WORKTREE/build/MediaRemoteAdapter.framework" ]]; then
  die "build/MediaRemoteAdapter.framework was not produced"
fi
rm -rf "$TARGET_DIR/MediaRemoteAdapter.framework"
cp -R "$WORKTREE/build/MediaRemoteAdapter.framework" "$TARGET_DIR/"

if [[ -e "$WORKTREE/build/MediaRemoteAdapterTestClient" ]]; then
  rm -f "$TARGET_DIR/MediaRemoteAdapterTestClient"
  cp -R "$WORKTREE/build/MediaRemoteAdapterTestClient" "$TARGET_DIR/"
fi

echo "==> Adapter vendoring complete"
