#!/bin/bash
# Installs KiwiDesk git hooks (symlinks into the clone's hooks folder).
# Runs from the main checkout or any of its worktrees: worktrees share
# one hooks folder, and the link points into the main checkout, which
# outlives every worktree (#4034).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if ! git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1
then
    echo "ERROR: not a git repository: $ROOT"
    exit 1
fi

COMMON="$(cd "$ROOT" && cd "$(git rev-parse --git-common-dir)" && pwd)"
HOOKS_DIR="$COMMON/hooks"
MAIN="$(git -C "$ROOT" worktree list --porcelain \
    | sed -n '1s/^worktree //p')"

mkdir -p "$HOOKS_DIR"
ln -sf "$MAIN/scripts/pre-commit" "$HOOKS_DIR/pre-commit"
chmod +x "$ROOT/scripts/pre-commit" "$ROOT/scripts/lint.sh" \
    "$ROOT/scripts/check-doc-anchors"
echo "Installed pre-commit hook -> $MAIN/scripts/pre-commit"
