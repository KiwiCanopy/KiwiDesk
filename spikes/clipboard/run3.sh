#!/bin/bash
# Spike for #4167, never merged. Runs the four device proofs on a
# built folder ($1) and writes the log to $2. Refuses to start
# unless input has been idle 300 s; takes an empty Desktop and
# returns to Desktop 1. keeper holds the owner's pasteboard and
# restores it unless someone else wrote it meanwhile; real input
# or a foreign write aborts the run. A posted key goes only to a
# target pid of this run. A grant prompt ends the run.
set -u
B=${1:?build folder}
LOG=${2:?log file}
W=$(dirname "$LOG")/clipwork
export CLIPPROBE_LOG=$LOG CLIPPROBE_OURS=$W/ours CLIPPROBE_ABORT=$W/abort
P=$B/ClipProbe.app/Contents/MacOS/ClipProbe
note() { echo "$(date +%s) [run] $*" >> "$LOG"; }
idle() { ioreg -c IOHIDSystem | awk '/HIDIdleTime/ {print int($NF/1e9); exit}'; }
stop_if_aborted() {
    [ -e "$W/abort" ] || return 0
    note "stopping: $(cat "$W/abort")"; exit 5
}
grants() { # stop at any permission prompt on screen
    "$P" windows
    if tail -30 "$LOG" | grep -qiE \
        'owner (universalAccessAuthWarn|tccd|SecurityAgent|UserNotificationCenter)'
    then
        note "a grant prompt is on screen: stopping"; exit 6
    fi
}

mkdir -p "$W"
rm -f "$W/abort" "$W/ours"
: > "$LOG"
i=$(idle)
note "idle ${i}s, macOS $(sw_vers -productVersion), KiwiDesk $(kiwidesk --version 2>&1 | head -1) running: $(pgrep -x KiwiDesk >/dev/null && echo yes || echo no)"
[ "$i" -ge 300 ] || { note "not idle, refusing"; exit 3; }
start=$(date +%s)

# An empty Desktop of the owner's, never one holding windows.
home=$(kiwidesk get_state | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["desktop"])')
picked=""
for n in 2 3 4 5 6 7 8 9; do
    kiwidesk focus_desktop "$n" >/dev/null 2>&1 || continue
    sleep 1.5
    now=$(kiwidesk get_state | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["desktop"])')
    [ "$now" = "$n" ] || continue
    owners=$("$P" layer0 | grep -vE '^(Dock|Window Server|Control Center|SystemUIServer|KiwiDesk|Spotlight|Notification Center|WindowManager|TextInputMenuAgent)$' | sort -u | tr '\n' ',')
    if [ -z "$owners" ]; then picked=$n; break; fi
    note "desktop $n holds windows of: $owners"
done
if [ -z "$picked" ]; then
    kiwidesk focus_desktop 1 >/dev/null 2>&1
    note "no empty Desktop found, refusing"; exit 7
fi
note "running on empty Desktop $picked (was on $home)"

"$B/keeper" 600 >> "$LOG" 2>&1 &
keeper=$!
started=()
cleanup() {
    for pid in "${started[@]}"; do kill "$pid" 2>/dev/null; done
    pkill -f "$B/ClipProbe.app/Contents/MacOS/ClipProbe" 2>/dev/null
    kill -TERM "$keeper" 2>/dev/null; wait "$keeper" 2>/dev/null
    kiwidesk focus_desktop 1 >/dev/null 2>&1
    note "back on Desktop 1; idle at end $(idle)s, run took $(( $(date +%s) - start ))s"
}
trap cleanup EXIT
sleep 1.5
stop_if_aborted

note "== 2 control: the same read with EnablePasteboardPrivacyDeveloperPreview on"
id=dev.kiwicanopy.spike.clipprobe3
defaults write "$id" EnablePasteboardPrivacyDeveloperPreview -bool yes
note "flag $(defaults read "$id" EnablePasteboardPrivacyDeveloperPreview)"
open -n -g "$B/ClipProbe.app" --env CLIPPROBE_LOG="$LOG" --args read
sleep 4
"$P" windows
sleep 4
"$P" windows
pkill -f "ClipProbe.app/Contents/MacOS/ClipProbe read" \
    && note "read still running after 8s, ended it"
sleep 1
"$P" windows
defaults delete "$id" 2>/dev/null
note "flag removed"
