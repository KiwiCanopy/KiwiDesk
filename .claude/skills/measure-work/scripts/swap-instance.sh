#!/bin/bash
# Swaps the running KiwiDesk for a scratch bundle and back (#1508).
# Usage: swap-instance.sh start <bundle.app> <state-file>
#        swap-instance.sh restore <state-file> [--more]
# `start` records the running app's bundle in <state-file>, stops it
# by its own path and opens <bundle.app>; `restore` stops that bundle
# and reopens the recorded one. Never a generic pkill: another
# session's build may be the one running.
# `start` records the sizes the owner set by hand, which a quit drops,
# and `restore` gives them back before it returns; `--more` leaves
# them for a later `restore` of the same run.
set -uo pipefail
EXE="Contents/MacOS/KiwiDesk"
. "$(cd "$(dirname "$0")/../../../.." && pwd -P)/scripts/owner-sizes.sh"

running() {  # full path of the running app executable, if any
    # Anchored at the end: a CLI call carries arguments, and a test
    # helper's path is an .xctest, so neither matches.
    local pid
    pid=$(pgrep -f "KiwiDesk\.app/$EXE\$" | head -1)
    [ -n "$pid" ] && ps -o command= -p "$pid"
}

pids_of() {  # pids whose whole command is bundle $1's executable
    local pid
    for pid in $(pgrep -f "KiwiDesk\.app/$EXE\$"); do
        [ "$(ps -o command= -p "$pid")" = "$1/$EXE" ] && echo "$pid"
    done
}

stop() {  # stop the app at bundle $1 and wait for its pids to go
    local pids pid
    pids=$(pids_of "$1")
    [ -z "$pids" ] && return 0
    for pid in $pids; do kill -TERM "$pid"; done
    for _ in $(seq 50); do
        [ -z "$(pids_of "$1")" ] && return 0
        sleep 0.2
    done
    echo "$1 did not exit (a modal sheet blocks TERM?)" >&2
    return 1
}

launch() {  # open bundle $1 and wait until it is the running app
    open "$1"
    for _ in $(seq 50); do
        [ "$(running)" = "$1/$EXE" ] && { echo "running: $1"; return 0; }
        sleep 0.2
    done
    echo "$1 did not start; running: $(running)" >&2
    return 1
}

case "${1:-}" in
start)
    # Physical path: LaunchServices runs the bundle under it, so a
    # symlinked spelling would match no running process.
    MINE="$(cd "${2:?bundle}" && pwd -P)"
    STATE="${3:?state file}"
    STATE="$(cd "$(dirname "$STATE")" && pwd -P)/$(basename "$STATE")"
    PREV="$(running)"
    PREV="${PREV%/$EXE}"
    # Its state file is the only word on what the owner was running.
    if [ "$(swapped_out "$PREV")" = "$STATE" ]; then
        echo "the swap in $STATE is up; run restore first" >&2
        exit 1
    fi
    printf 'prev=%s\nmine=%s\n' "$PREV" "$MINE" > "$STATE"
    if [ -n "$PREV" ]; then
        record_sizes "$PREV" "$STATE" \
            || { rm -f "$STATE"; exit 1; }
        echo "stopping: $PREV"
        stop "$PREV" || exit 1
    fi
    launch "$MINE"
    ;;
restore)
    STATE="${2:?state file}"
    STATE="$(cd "$(dirname "$STATE")" && pwd -P)/$(basename "$STATE")"
    PREV=$(sed -n 's/^prev=//p' "$STATE")
    MINE=$(sed -n 's/^mine=//p' "$STATE")
    stop "$MINE" || exit 1
    # Never open a second instance beside one still running.
    STILL="$(running)"
    if [ -n "$STILL" ]; then
        echo "not restoring: still running $STILL" >&2
        exit 1
    fi
    [ -n "$PREV" ] || { echo "nothing to restore"; exit 0; }
    launch "$PREV" || exit 1
    give_back_sizes "$PREV" "$STATE" "${3:-}"
    exit 0
    ;;
*)
    sed -n 2,11p "$0"; exit 2
    ;;
esac
