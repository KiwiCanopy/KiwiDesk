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
    state=$(cat "$HELD" 2> /dev/null)
    [ -f "$state" ] || return 0
    # The owner's own, back without its script's end: nothing is out.
    [ "$(sed -n 's/^prev=//p' "$state")" = "$1" ] || echo "$state"
}

record_sizes() {  # of the KiwiDesk at $1, for the swap with state $2
    [ -z "$(swapped_out "$1")" ] || return 0
    echo "$2" > "$HELD"
    "$TOOLS/desk-sizes" record "$1" "$SIZES"
}

give_back_sizes() {  # to the owner's KiwiDesk at $1, reopened by the
                     # swap with state $2; `--more` as $3 leaves them
                     # to a later swap of the same run
    local out
    out=$(cat "$HELD" 2> /dev/null)
    # What this swap reopened is itself a stand-in.
    [ "$out" != "$2" ] && [ -n "$(swapped_out "$1")" ] && return 0
    rm -f "$HELD"
    [ -f "$SIZES" ] || return 0
    if [ "${3:-}" = --more ]; then
        echo "sizes: left for this run's last swap to give back"
        return 0
    fi
    "$TOOLS/desk-sizes" restore "$1" "$SIZES" && return 0
    echo "sizes: still owed; run scripts/test-desk sizes" \
        "while nobody is at the Mac"
    return 1
}
