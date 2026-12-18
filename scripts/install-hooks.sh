#!/bin/bash
# Installs KiwiDesk git hooks (symlinks into the folder git runs hooks
# from). Runs from the main checkout or any of its worktrees: worktrees
# share one hooks folder, and the link points into the main checkout,
# which outlives every worktree (#4034).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if ! git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1
then
    echo "ERROR: not a git repository: $ROOT"
    exit 1
fi

# --git-path follows core.hooksPath and may answer relative to ROOT.
HOOKS_DIR="$(cd "$ROOT" && git rev-parse --git-path hooks)"
case "$HOOKS_DIR" in
    /*) ;;
    *) HOOKS_DIR="$ROOT/$HOOKS_DIR" ;;
esac
MAIN="$(git -C "$ROOT" worktree list --porcelain \
    | sed -n '1s/^worktree //p')"
HOOK="$MAIN/scripts/pre-commit"

# A bare main entry has no scripts/; a dangling link is a hook git
# skips without a word.
if [ ! -f "$HOOK" ]; then
    echo "ERROR: no $HOOK to link (is the main checkout bare?)"
    exit 1
fi

mkdir -p "$HOOKS_DIR"
ln -sf "$HOOK" "$HOOKS_DIR/pre-commit"
chmod +x "$HOOK" "$ROOT/scripts/lint.sh" "$ROOT/scripts/check-doc-anchors"
echo "Installed pre-commit hook -> $HOOK"
