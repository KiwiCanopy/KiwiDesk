@testable import KiwiDeskCore

/// The register `SpaceStoreDoorParityTests` holds the stores to:
/// which stores exist, and why a door may leave one on the old
/// Space. Everything without a reason is owed the door.
extension SpaceStoreDoorParityTests {
    enum Door: Hashable {
        /// `moveMembers`, a held Space's renumber: the store leaves
        /// the old id and names the new one.
        case renumber
        /// `refileHeldSpaces`, a held Space filed into its origin
        /// under another number: the store leaves the old id and
        /// names the origin, or `stays` says why not.
        case goHome
        /// `renameLiveSpaces`, a live Space's rename (#4362).
        case rename
        /// `forwardWindows(of:to:)`, the one Space drop.
        case drop
    }

    static let register: Set<String> = [
        "core.drawnSpaceModes", "core.fallbackSpace",
        "core.healedSpaces", "core.initDeclaredSpaces",
        "core.spacePins",
        "state.appRules", "state.heldSpaces",
        "state.owedShortcutDrops", "state.placeholderSpace",
        "state.pocket", "state.spawnOverride", "state.temporaryArmed",
        "state.tilingToggles", "state.trackCapacities",
        "tiler.cellPlates", "tiler.monocleShownMembers",
        "tiler.runCovers",
        "memory.areaSpaces", "memory.honoredFocus",
        "memory.owedSizeChecks", "memory.sessionRatios",
        "memory.sizesLeft", "memory.stackFlips",
        "memory.tilingToggleDesktop", "memory.tilingToggles",
        "memory.virtualSpaces",
    ]

    private static let config =
        "the arrangement or config that declares the number owns it, "
        + "and every apply writes it whole"
    private static let mirror = "mirrored in whole ahead of every event"
    private static let capacity =
        "mirrored in whole ahead of each arrival, whose fold alone "
        + "reads it"
    private static let cursor =
        "a Desktop's cursor, honored only while its Space is a live "
        + "candidate (`virtualSpaceTarget`, `areaSpaceTarget`), "
        + "refiled at each departure"
    private static let pass = "rewritten whole by every retile"
    private static let owed =
        "shortcuts still to go for that number, paid at the next "
        + "retile; the number stays taken until then (#1827)"

    /// Stores no door needs to reach.
    private static let always: [String: String] = [
        "core.drawnSpaceModes": pass,
        "core.fallbackSpace": config,
        "core.initDeclaredSpaces": config,
        "state.appRules": config,
        "state.owedShortcutDrops": owed,
        "state.placeholderSpace":
            "the boot seed, ruled on by the next config load (#1526)",
        "state.spawnOverride": mirror,
        "state.trackCapacities": capacity,
        "memory.areaSpaces": cursor,
        "memory.virtualSpaces": cursor,
        "tiler.cellPlates": pass,
        "tiler.runCovers": pass,
    ]

    /// Door → store → why it may still name the old Space after it.
    static let left: [Door: [String: String]] = [
        .renumber: always.merging([
            "core.spacePins": config,
            "core.healedSpaces":
                "the apply that claims the number retires its seed "
                + "(`retireHealedSpaces`, #1175)",
            "state.temporaryArmed":
                "`HeldOrigin.temporary` carries it; the go-home arms "
                + "it again (#1790)",
        ]) { $1 },
        .goHome: always,
        .rename: always.filter {
            ![
                "core.fallbackSpace", "core.initDeclaredSpaces",
                "memory.areaSpaces", "memory.virtualSpaces",
            ].contains($0.key)
        },
        .drop: always.merging([
            "state.heldSpaces":
                "the caller ends the hold, whose origin owns the "
                + "dropped sizes until then (`endHold`, #2921)"
        ]) { $1 },
    ]

    /// Store → why a Space going home leaves it behind.
    static let stays: [String: String] = [
        "core.spacePins": "the returning arrangement pins its own",
        "core.healedSpaces":
            "a heal seed's entry, which its Space's drop ends (#3807)",
        "state.heldSpaces": "the hold ends here",
        "state.temporaryArmed":
            "the origin is declared, so it is no temporary Space",
    ]
}
