/// Whether a window is floating for the purposes of a float
/// safety NET: its own flag, OR a space whose mode places
/// nothing (#500, #1178).
///
/// `FloatingLayout.calculateGeometry` returns no frames, so a
/// `.floating` space's members are unmanaged in exactly the way
/// a flag-floating window is — no layout will ever move them
/// back, which is what makes a net theirs too.
///
/// **A consumer that means effective float asks here: a NET
/// asks it, and a VERB asks it once ruled.** A net is a
/// correction that places a window nothing else will — the bar
/// clamp, the stash capture, the display-crossing re-anchor. A
/// verb is a user's explicit ask, and whether one should reach
/// a floating-mode member is a product question per verb, which
/// this type does not answer.
///
/// This docstring is the one roster of which verbs — and which
/// readers that are no verb, a ring or a raise — are ruled.
/// `resize` is ruled onto the predicate (#1184,
/// `FloatingResizeCommandTests`), standing down for a
/// native-fullscreen window (#670) on both arms — one arm alone
/// would put the divergence the crossing removed back at that
/// one window — and it stands the VERB down, not the float
/// ROUTE, which would drop the press into the layout and let a
/// window nothing places move its neighbours. Judging a resized
/// float's aspect lock takes the same predicate as its verb (#2973).
/// #1286 swept the
/// flag's readers and ruled two more: the unfocused focus ring
/// reaches every float, so it asks neither the flag nor this
/// (owner ruling 2026-09-13, `FloatingModeRingTests`), and
/// the float-tier raise stands down after a focus that lands on
/// one and takes no floating-mode member as its FLOOR
/// (`KiwiCore+ZOrderFloats.raiseFloatsAbove`, `floatRaiseFloor`,
/// `FloatingModeRaiseTests`) while its TARGETS stay the flag's,
/// there being no tiled plane in a floating-mode space to lift
/// over. The float PLACEMENT of `make_floating` /
/// `toggle_floating` (#1674), of a move verb's entry into a
/// floating Space (#1708) and of a detection flip over a tiled
/// window (#1820, `DetectedFloatPlacementTests`) is ruled onto it: a
/// window already an effective float keeps its frame, since a
/// floating-mode member's frame is the user's, and the placement's cascade
/// steps off every effective float of the Space
/// (`FloatPlacementCommandTests`, `FloatMovePlacementTests`).
/// The PRESENTING door (#1788, `KiwiCore.presents`) routes
/// through it — a tiled slot a gapless layout sizes to its screen
/// is no slide show; that docstring rosters its own readers.
/// The minimum window size a window is floored to is ruled onto
/// it (#2237, `KiwiCore.minWindowSize(of:)`): every effective
/// float takes Floating's, so one window always has one floor.
/// `swap` by window id (#2509) trades an effective float's frame
/// for a tiled window's slot and refuses two, judged where it
/// plays out (`isEffectiveFloatForPlacement`, #2887,
/// `SwapFloatTradeTests`); its flag move reads the flag by ruling,
/// a floating-mode member floating by its Space.
/// `center_floating` (#3007) and `move_floating` (#2972) act on the
/// focus anchor, judged there too: they refuse an anchor that is no
/// effective float and re-file none (`FloatCentreCommandTests`,
/// `FloatNudgeCommandTests`).
/// Ruled to STAY on the flag: the Space Bar float badge and
/// the group-breaking beside it (`KiwiCore+SpaceBarItems`), which
/// mark the exception to a space's layout and in a floating-mode
/// space have none to mark (owner ruling 2026-09-13,
/// `SpaceBarBadgeTests`) — and the on-window floating mark
/// beside it, for the same reason (#1799,
/// `KiwiCore+StickyMarks`, `FloatingMarkDriverTests`) and KiwiHub's
/// row mark (#3769, `KiwiCore+JumpList`) — and the
/// arrival's screen-home
/// stand-down (`StateCoordinator.screenHome`, #1362): the flag
/// TRAVELS with the window and survives a re-file, so a flag
/// float keeps its home wherever it lands, while floating-mode
/// membership is the SPACE's and is exactly what a re-file
/// changes — a member arriving on another screen follows the
/// screen, its home having no frame to bring it over. The hand
/// DROP onto another display (#1686, `relocateDroppedFloat`)
/// re-files every float, flag or floating-mode, and reads the
/// flag only to decide whether one is owed: a floating-mode
/// member landing on a TILED Space takes the float verb's user
/// float, or the layout would tile it; onto a floating Space
/// it takes none (owner rulings 2026-09-26,
/// `FloatDropRefileTests`). `toggle_floating` is ruled to STAY on
/// the flag (#1697): in a floating-mode Space every member is an
/// effective float and none can tile, so reading the effective
/// state would make every press write the same no-op, while the
/// flag is the window's own intent that travels with it — whether
/// it keeps floating once it leaves the Space or the Space leaves
/// floating mode (`ToggleFloatingFlagTests`). A Tile — the
/// toggle's included — refuses on DETECTION's verdict alone
/// (#1810, `TileReturnsToRulesTests`): a floating-mode member is
/// no refusal, the flag being what the Tile writes. The bar menus'
/// Float/Tile row and its submenu ticks (#1518) stay on the flag
/// for the same reason: they label what their verbs write.
/// `explain_window` (#1685) reports the flag AND this predicate's
/// answer, and names the flag as the cause only where
/// `tileRefusal(of:)` gives none, since #1810 makes a flag without
/// a verdict the user's. Every
/// other reader
/// is the flag's own
/// identity, a net already routed here, or a "tiled member"
/// question — the negation below — and
/// `FloatFlagReaderCensusTests` holds that census per file, so a
/// new `.isFloating` read reds until it is classified there; the
/// argument per reader is the comment on #1286. A verb or reader
/// ruled later states its own stand-down — always the verb's,
/// never the route's.
///
/// Not the negation, either: the drag paths' "is this window a
/// TILED member of this space" chains chain membership and
/// existence beside the mode, and an unknown window is neither
/// floating nor tiled — `!applies` would call it tiled.
public enum EffectiveFloat {
    /// `mode` is the space the window is being judged ON — the
    /// TARGET space for a move, the space a drop LANDED in, the
    /// current one otherwise. Nil (a space the caller cannot
    /// name) is not floating: a caller that cannot name the
    /// space cannot claim the exemption. A TRAVELER — a tiled
    /// sticky rendering on a space it is no member of — takes
    /// the space it RENDERS on where the consumer plays out
    /// there (the re-home, #1217) and nil where
    /// the consumer's strips or slots are a MEMBER's (the drop
    /// clamp, the raise): `KiwiCore.isEffectiveFloatOnActiveSpace`
    /// is the one door for the latter.
    public static func applies(
        isFloating: Bool,
        mode: LayoutMode?
    ) -> Bool {
        isFloating || mode == .floating
    }
}
