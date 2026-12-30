@testable import KiwiDeskCore

/// The register `WindowStoreDoorParityTests` holds the stores to:
/// which stores exist, and why a door may leave one naming the
/// window. Everything without a reason is owed the door.
extension WindowStoreDoorParityTests {
    enum Door: Hashable {
        /// `.windowRekeyed` must drop the vanished id.
        case rekeyDrops
        /// `.windowRekeyed` must hand the new id what the old had.
        case rekeyCarries
        /// `.windowDestroyed`, judged a close.
        case close
        /// `.windowHidden`, then the app's exit by pid.
        case exitAfterHide
        /// A vanish, then a census that hosts the window nowhere.
        case prune
        /// `discardSavedArrangement` (#634).
        case reset
    }

    static let register: Set<String> = [
        "core.desktopMoveDepartures", "core.lastLeftClick",
        "core.ownFronts", "core.pendingFocusRaise",
        "core.pendingMouseWarp", "core.recentReturns",
        "core.refiledWindows", "core.selfRaiseStamps",
        "core.stickyReachInFlightAt", "core.zOrderRaiseEchoes",
        "state.awayWindows", "state.closedDepartures",
        "state.departedOwners", "state.departedSlots",
        "state.floatAspects", "state.floatFrames",
        "state.focusRecency", "state.keptIntents",
        "state.maximizedFloatReturn", "state.rememberedSpaces",
        "state.restoredFrames", "state.returningFocus",
        "state.screenChangePlacements",
        "state.stickyReachOverrides", "state.tiledOverRule",
        "state.titledRulePending", "state.unjudgedFilings",
        "state.userFloated",
        "tiler.cellPlates", "tiler.dragExemptWindow",
        "tiler.issuedCorroborationProbes", "tiler.maximizeEndedByDrag",
        "tiler.monocleShownMembers", "tiler.stashSent",
        "tiler.stashedFrames", "tiler.stateChangeWindows",
        "tiler.userResizedWindows",
    ]

    private static let click =
        "one press, read by age and replaced by the next"
    private static let warp =
        "asks at its payment whether the window still has the focus"
    private static let raise =
        "asks at its payment whether the window still has the focus"
    private static let reach =
        "pruned by age at each read, and read only against the "
        + "windows carried now (#1145)"
    private static let mirror =
        "mirrored in ahead of each arrival and consumed by it; "
        + "`DesktopMemory.returnFocus` is the store (#1207)"
    private static let reopen =
        "what the window's own reopen is judged by, consumed at the "
        + "next arrival under this id (#1414, #1561)"
    private static let pass = "the pass behind the event rebuilds or drains it"
    private static let gesture = "the re-key aborts the gesture"
    private static let sweep =
        "the next pass drops a capture whose window neither the state "
        + "nor the away ledger knows (#1352)"
    private static let own =
        "the window's own state or choice, which its close ends: the "
        + "reset forgets where windows were saved, not what they are"

    /// Stores no door needs to reach, at every door.
    private static let always: [String: String] = [
        "core.lastLeftClick": click,
        "core.pendingMouseWarp": warp,
        "core.stickyReachInFlightAt": reach,
        "state.returningFocus": mirror,
    ]

    /// The same at the re-key, which moves the press and the warp.
    private static let followed = always.filter {
        !["core.lastLeftClick", "core.pendingMouseWarp"].contains($0.key)
    }

    /// Door → store → why it may still name the window after it.
    static let left: [Door: [String: String]] = [
        .rekeyDrops: followed,
        .rekeyCarries: followed.merging([
            "core.refiledWindows": pass,
            "tiler.cellPlates": pass,
            "tiler.dragExemptWindow": gesture,
            "tiler.issuedCorroborationProbes": pass,
            "tiler.maximizeEndedByDrag": gesture,
            "tiler.stateChangeWindows": pass,
            "tiler.userResizedWindows": pass,
        ]) { $1 },
        .close: always.merging([
            "core.pendingFocusRaise": raise,
            "state.closedDepartures": reopen,
            "state.departedSlots": reopen,
            "state.rememberedSpaces": reopen,
        ]) { $1 },
        .exitAfterHide: always.merging([
            "core.desktopMoveDepartures":
                "a move verb's record, read by age (#1345)",
            "core.pendingFocusRaise": raise,
        ]) { $1 },
        .prune: always.merging([
            "core.pendingFocusRaise": raise,
            "tiler.stashSent": sweep,
            "tiler.stashedFrames": sweep,
        ]) { $1 },
        .reset: always.merging(
            [
                "core.desktopMoveDepartures", "core.ownFronts",
                "core.pendingFocusRaise", "core.recentReturns",
                "core.refiledWindows", "core.selfRaiseStamps",
                "core.zOrderRaiseEchoes", "state.floatAspects",
                "state.floatFrames", "state.focusRecency",
                "state.keptIntents", "state.maximizedFloatReturn",
                "state.stickyReachOverrides", "state.tiledOverRule",
                "state.userFloated", "tiler.cellPlates",
                "tiler.dragExemptWindow",
                "tiler.issuedCorroborationProbes",
                "tiler.maximizeEndedByDrag",
                "tiler.monocleShownMembers", "tiler.stashSent",
                "tiler.stashedFrames", "tiler.stateChangeWindows",
                "tiler.userResizedWindows",
            ].reduce(into: [:]) { $0[$1] = own }
        ) { $1 },
    ]
}
