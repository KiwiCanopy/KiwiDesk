# Sourced by scripts/test-desk and by fixture-desk.sh and
# swap-instance.sh of the measure-work skill: what each owes the
# owner for quitting their KiwiDesk, whose hand-set sizes a quit drops.
#
# `record_sizes` comes before the quit, `give_back_sizes` after the
# owner's KiwiDesk runs again. All share one file, so sizes one script
# still owes are given back by the next, or by scripts/test-desk sizes.
# $HELD names the state file of the swap that has the owner's KiwiDesk
# out: sizes are recorded and given back on that KiwiDesk alone, never
# on a build being measured.
TOOLS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SIZES="${TMPDIR:-/tmp}/kiwidesk-test-desk.sizes"
HELD="$SIZES.held"
IO="${KIWIDESK_DESK_IO:-$TOOLS/desk-io}"

swapped_out() {  # the state file of a swap under which the KiwiDesk
                 # at $1 stands in for the owner's, if there is one
    local state
    # Older than any run: its script died.
    [ -n "$(find "$HELD" -mmin -720 2> /dev/null)" ] || return 0
    state=$(cat "$HELD")
    [ -f "$state" ] || return 0
    # The owner's own, back without its script's end: nothing is out.
    # The same bundle may be the one measured, which nothing tells apart.
    grep -qxF "prev=$1" "$state" && ! grep -qxF "mine=$1" "$state" \
        && return 0
    echo "$state"
}

record_sizes() {  # of the KiwiDesk at $1, for the swap with state $2.
                  # Where it fails the caller must not quit that
                  # KiwiDesk: the sizes would be gone
    local out
    out=$(swapped_out "$1")
    if [ -n "$out" ]; then
        echo "sizes: not recorded, the swap in $out is still up"
        return 0
    fi
    if ! "$TOOLS/desk-sizes" record "$1" "$SIZES"; then
        if [ "${KIWIDESK_LOSE_SIZES:-}" != 1 ]; then
            echo "sizes: not recorded, so $1 keeps running; to quit it" \
                "and lose them, set KIWIDESK_LOSE_SIZES=1" >&2
            return 1
        fi
        echo "sizes: not recorded; going on, as KIWIDESK_LOSE_SIZES asks"
    fi
    echo "$2" > "$HELD"
}

give_back_sizes() {  # to the owner's KiwiDesk at $1, reopened by the
                     # swap with state $2; `--more` as $3 leaves them
                     # to a later swap of the same run
    local out
    out=$(swapped_out "$1")
    # What this swap reopened is itself a stand-in.
    if [ -n "$out" ] && [ "$out" != "$2" ]; then
        echo "sizes: not given back, the swap in $out is still up"
        return 0
    fi
    rm -f "$HELD"
    [ -f "$SIZES" ] || return 0
    if [ "${3:-}" = --more ]; then
        echo "sizes: left for this run's last swap to give back"
        return 0
    fi
    "$TOOLS/desk-sizes" restore "$1" "$SIZES" && return 0
    [ ! -f "$SIZES" ] || echo "sizes: still owed;" \
        "run scripts/test-desk sizes while nobody is at the Mac"
    return 1
}
