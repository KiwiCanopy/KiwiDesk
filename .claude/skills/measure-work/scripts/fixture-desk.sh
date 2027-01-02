#!/bin/bash
# The fixed desk a release comparison measures on (#1910).
# Usage: fixture-desk.sh up <bundle.app> <state-dir> [extra.lua]
#        fixture-desk.sh down <state-dir> [--more]
# `up` stops the running KiwiDesk by its own path, points
# ~/.config/KiwiDesk at a fresh Lua-only config (every release reads
# init.lua and none migrates it, where an older build refuses a newer
# gui.json), opens <bundle.app> and files a known set of windows,
# one layout per Space:
#   Space 2 bsp       — 3 subject A
#   Space 3 scrolling — 2 subject A + 2 VS Code at "50%" slots, two
#                       scrolled out (VS Code is the slow-AX
#                       Electron case parks pay for)
#   Space 4 floating  — 2 subject B
#   Space 5 stack     — 3 subject B
#   Space 6 monocle   — 3 subject B
# Subjects A and B are scripts/desk-subject's app, built into the
# state dir under two bundle ids; VS Code runs as its own instance on
# a throwaway user-data-dir there, never the owner's (#4203).
# Terminal is left out: its new windows open on the Desktop its
# restored ones live on, not the one shown (measured 2026-10-09).
# Space 1 is the floating park the GPU load's Safari lands in.
# Run it on an EMPTY macOS Desktop: the windows open where you are,
# and the owner's own windows stay on theirs. Measure pairs 2↔3,
# 3↔4 and 5↔6. `down` stops only the processes `up` started from the
# state dir. Once the fixture's KiwiDesk has quit, it restores the
# config link and reopens the KiwiDesk that was running. Run `down`
# before the next bundle's `up`, so every bundle starts fresh.
# `up` records the sizes the owner set by hand, which a quit drops, and
# `down` gives them back before it returns; `--more` leaves them for
# the `down` of the run's last bundle.
# [extra.lua] is appended to the config, for a setting one release
# has and an older one lacks — e.g. turning 2.2.0's Space-switch
# slide off so it compares with a release whose default does not.
set -uo pipefail
EXE="Contents/MacOS/KiwiDesk"
LINK="$HOME/.config/KiwiDesk"
# A build from #2324 on keeps its snapshots here, outside the link.
MACHINE="$HOME/Library/Application Support/KiwiDesk"
SNAPSHOTS=(".state_snapshot" ".session_snapshot")
HERE="$(cd "$(dirname "$0")/../../../.." && pwd -P)"
SUBJECT_ID="org.kiwidesk.test-desk-subject"
. "$HERE/scripts/owner-sizes.sh"
CODE="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"

running() {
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

stop() {  # TERM the app at bundle $1 and wait for it to go
    local pid
    for pid in $(pids_of "$1"); do kill -TERM "$pid"; done
    for _ in $(seq 50); do
        [ -z "$(pids_of "$1")" ] && return 0
        sleep 0.2
    done
    echo "fixture-desk: $1 did not exit (a modal sheet?)" >&2
    return 1
}

launch() {
    open "$1"
    for _ in $(seq 50); do
        [ "$(running)" = "$1/$EXE" ] && return 0
        sleep 0.2
    done
    echo "fixture-desk: $1 did not start" >&2
    return 1
}

write_config() {
    rm -rf "$1" && mkdir -p "$1"
    cat > "$1/init.lua" <<'LUA'
-- #1910 fixed desk. Lua-owned, so no gui.json is seeded.
KiwiDesk.set_mode(1, "floating")
KiwiDesk.set_mode(2, "bsp")
KiwiDesk.set_mode(3, "scrolling")
KiwiDesk.set_mode(4, "floating")
KiwiDesk.set_mode(5, "stack")
KiwiDesk.set_mode(6, "monocle")
scroll.set_slot_size("50%")
-- Every animation both releases know, pinned to the shipped
-- defaults, so a default moving in a release cannot move a row.
-- The Space-switch animation and the Monocle flip differ between
-- releases (3.0.0 retired both): a 2.x bundle states each in
-- [extra.lua], animations.set_on_monocle_focus(false) for parity
-- with 3.0.0.
animations.set_duration(150)
animations.set_scroll_duration(150)
animations.set_on_expand(true)
animations.set_expand_duration(750)
animations.set_on_scrolling(true)
animations.set_on_window_resize(true)
animations.set_on_window_swap(true)
animations.set_on_relayout(true)
app_rules = { ["com.apple.Safari"] = "1" }
LUA
}

subject() {  # $1 = state dir, $2 = a or b: build subject $2 there
    local up
    up=$(printf '%s' "$2" | tr a-z A-Z)
    "$HERE/scripts/desk-subject" "$1/KDSubject$up.app" \
        "$SUBJECT_ID.$2" && echo "$1/KDSubject$up.app"
}

open_windows() {  # $1 = subject bundle, $2 = how many, $3 = report
    rm -f "$3" "$3.part"
    open -n -a "$1" --args --windows "$2" --report "$3"
    for _ in $(seq 50); do [ -f "$3" ] && return 0; sleep 0.2; done
    echo "fixture-desk: $1 reported no window" >&2
    return 1
}

code_window() {  # $1 = state dir: one window of the desk's VS Code
    "$CODE" -n --user-data-dir "$1/vscode/data" \
        --extensions-dir "$1/vscode/ext" >/dev/null 2>&1
}

started() {  # pids `up` started from state dir $1, and nothing else
    local pid cmd dir
    for pid in $(pgrep -U "$(id -u)" -f "KDSubject|vscode/data"); do
        cmd=$(ps -ww -o command= -p "$pid")
        # As resolved, or as typed before /private was resolved; VS
        # Code by its flag, never a mere mention of the path.
        for dir in "$1" "${1#/private}"; do
            case "$cmd" in
            "$dir/KDSubject"?.app/Contents/MacOS/*) echo "$pid"; break ;;
            *--user-data-dir?"$dir/vscode/data"*) echo "$pid"; break ;;
            esac
        done
    done
}

reap() {  # stop what `started` lists at $1; 1 if any outlived KILL
    local pid
    for pid in $(started "$1"); do kill -TERM "$pid"; done
    for _ in $(seq 50); do
        [ -z "$(started "$1")" ] && return 0
        sleep 0.2
    done
    for pid in $(started "$1"); do kill -KILL "$pid"; done
    sleep 1
    [ -z "$(started "$1")" ] && return 0
    echo "fixture-desk: still running: $(started "$1" | tr '\n' ' ')" >&2
    return 1
}

tracked() {  # how many fixture windows the instance tracks
    "$1" get_state | python3 -c '
import json, sys
apps = (sys.argv[1] + ".a", sys.argv[1] + ".b", "com.microsoft.vscode")
wins = json.load(sys.stdin)["windows"]
print(sum(w["bundle_id"].lower() in apps for w in wins))
' "$SUBJECT_ID"
}

file_windows() {  # move each new window into its layout's Space
    # A launched app's first windows can arrive seconds late, through
    # the heal sweep, so wait until all fifteen are tracked.
    for _ in $(seq 60); do
        [ "$(tracked "$1")" -ge 15 ] && break
        sleep 0.5
    done
    "$1" get_state | python3 -c '
import json, sys
plan = {sys.argv[1] + ".a": ["2"] * 3 + ["3"] * 2,
        "com.microsoft.vscode": ["3"] * 2,
        sys.argv[1] + ".b": ["4"] * 2 + ["5"] * 3 + ["6"] * 3}
state = json.load(sys.stdin)
park = next(s for s in state["spaces"] if s["id"] == "1")
apps = {w["id"]: w["bundle_id"].lower() for w in state["windows"]}
for wid in sorted(park["windows"]):
    targets = plan.get(apps.get(wid), [])
    if targets:
        print(targets.pop(0), wid)
left = {k: len(v) for k, v in plan.items() if v}
if left:
    print("missing", left, file=sys.stderr)
' "$SUBJECT_ID" | while read -r space wid; do
        "$1" move_to_space "$space" "$wid" >/dev/null
    done
}

verify_desk() {  # refuse a desk that is not exactly the fifteen
    # A stray window (a launch panel turned document) moved a
    # release comparison by 14 AX calls a switch (2026-10-18).
    local n
    n="$(tracked "$1")"
    [ "$n" = 15 ] && return 0
    echo "fixture-desk: $n fixture windows tracked, want 15;" \
        "run down, close the strays, then up again" >&2
    return 1
}

case "${1:-}" in
file)  # re-run the filing alone against a running instance
    file_windows "${2:?bundle}/$EXE"
    verify_desk "${2:?bundle}/$EXE" || exit 1
    ;;
up)
    MINE="$(cd "${2:?bundle}" && pwd -P)"
    DIR="${3:?state dir}"; mkdir -p "$DIR"
    if [ ! -L "$LINK" ]; then
        echo "fixture-desk: $LINK is not a symlink; refusing" >&2
        exit 1
    fi
    # A second `up` before `down` would set the fixture's own
    # snapshots aside as the owner's.
    if [ -f "$(dirname "$(readlink "$LINK")")/state" ]; then
        echo "fixture-desk: a fixture is up; run down first" >&2
        exit 1
    fi
    DIR="$(cd "$DIR" && pwd -P)"
    # A reused state dir: a last run's subjects, reports or VS Code
    # profile would answer for this one.
    if [ -n "$(started "$DIR")" ]; then
        echo "fixture-desk: $DIR still runs a subject; run down" >&2
        exit 1
    fi
    rm -rf "$DIR"/KDSubject?.app "$DIR"/report.* "$DIR/vscode"
    A="$(subject "$DIR" a)" && B="$(subject "$DIR" b)" || exit 1
    PREV="$(running)"; PREV="${PREV%/$EXE}"
    printf 'prev=%s\nmine=%s\nlink=%s\n' \
        "$PREV" "$MINE" "$(readlink "$LINK")" > "$DIR/state"
    # Stop first, so the owner's build writes its snapshot into its
    # own folders, never into the fixture; then set the machine
    # folder's aside, which the link does not separate.
    if [ -n "$PREV" ]; then
        record_sizes "$PREV" "$DIR/state" \
            || { rm -f "$DIR/state"; exit 1; }
        stop "$PREV" || exit 1
    fi
    mkdir -p "$DIR/aside"
    for f in "${SNAPSHOTS[@]}"; do
        [ -e "$MACHINE/$f" ] && mv "$MACHINE/$f" "$DIR/aside/"
    done
    write_config "$DIR/config"
    [ -n "${4:-}" ] && cat "$4" >> "$DIR/config/init.lua"
    ln -sfn "$DIR/config" "$LINK"
    launch "$MINE" || exit 1
    sleep 5
    "$MINE/$EXE" focus_space 1 >/dev/null
    open_windows "$A" 5 "$DIR/report.a" || exit 1
    open_windows "$B" 8 "$DIR/report.b" || exit 1
    code_window "$DIR"; sleep 3
    code_window "$DIR"
    sleep 4
    file_windows "$MINE/$EXE"
    sleep 1
    verify_desk "$MINE/$EXE" || exit 1
    "$MINE/$EXE" focus_space 2 >/dev/null
    "$MINE/$EXE" get_state
    ;;
down)
    DIR="$(cd "${2:?state dir}" && pwd -P)" || exit 1
    get() { sed -n "s/^$1=//p" "$DIR/state"; }
    MINE="$(get mine)"; PREV="$(get prev)"
    # Still running, it holds the fixture's config and machine folder:
    # put nothing back under it, and run down again once it is gone.
    stop "$MINE" || {
        echo "fixture-desk: the desk is still up, nothing was put" \
            "back; quit its KiwiDesk, then run down again" >&2
        exit 1
    }
    # Only what `up` started from the state dir: the subjects and the
    # desk's own VS Code instance (#4203).
    reap "$DIR"; left=$?
    # One set aside is the owner's. A live one with none aside is the
    # fixture's only while the link is: after an earlier `down` it is
    # the owner's own.
    fixture=; [ "$LINK" -ef "$DIR/config" ] && fixture=1
    for f in "${SNAPSHOTS[@]}"; do
        if [ -e "$DIR/aside/$f" ]; then
            mv -f "$DIR/aside/$f" "$MACHINE/"
        elif [ -n "$fixture" ]; then
            rm -f "$MACHINE/$f"
        fi
    done
    ln -sfn "$(get link)" "$LINK"
    echo "config link: $(readlink "$LINK")"
    if [ -n "$PREV" ]; then
        if launch "$PREV"; then
            echo "running: $PREV"
            give_back_sizes "$PREV" "$DIR/state" "${3:-}"
        else
            left=1
        fi
    fi
    exit "$left"
    ;;
*)
    sed -n '2,/^set /p' "$0" | sed '$d'; exit 2
    ;;
esac
