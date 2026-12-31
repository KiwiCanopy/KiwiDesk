import Foundation

extension SetupBundle {
    /// Supported bundle format version: a refusal signal, not a
    /// compatibility shim. A backup outlives the build and
    /// `JSONDecoder` is lenient, so a future-format bundle would
    /// decode with data silently dropped; the integer refuses it.
    /// A bump on `[Profile]` alone leaves `GuiConfig`'s format
    /// where it is, for the reason its doc gives.
    public static let currentFormat = history.last!.format

    /// Every bump, oldest first (#4008).
    static let history: [FormatBump] = [
        .bump(1, 606),
        // owner ruling 2026-08-19
        .bump(2, nil),
        .bump(3, 1020),
        .bump(4, 1147),
        .bump(5, 1255),
        .bump(6, 1369, "glassFillBundleFormat"),
        .bump(7, 1354, "trackLiftBundleFormat"),
        .bump(8, 1436),
        .bump(9, 1530),
        .bump(10, 1609),
        .bump(11, 1393),
        .bump(12, 1517, "shelfBundleFormat"),
        // with #1621
        .bump(13, 1620, "overlayGlassBundleFormat"),
        .bump(14, 1674),
        .bump(15, 1684),
        .bump(16, 1731, "barEdgeBundleFormat"),
        .bump(17, 1528),
        .bump(18, 1752, "profileLookBundleFormat"),
        .bump(19, 1528),
        .bump(20, 1797, "spaceChordBundleFormat"),
        .bump(21, 1956),
        .bump(22, 1511),
        .bump(23, 2022),
        .bump(24, 1931),
        // withdrawn by #2228
        .bump(25, 2143),
        .bump(26, 2265),
        .bump(27, 2309),
        .bump(28, 2324),
        .bump(29, 2324, "profileIDBundleFormat"),
        .bump(30, 2324),
        .bump(31, 761),
        .bump(32, 2237),
        // #761's step for a bundle 32 stamped
        .bump(33, 761),
        .bump(34, 2460, "shortcutBaseBundleFormat"),
        // owner ruling 2026-10-21
        .bump(35, nil),
        .bump(36, 2517),
        .bump(37, 2524),
        .bump(38, 2235),
        .bump(39, 2493),
        .bump(40, 2446, "pocketChordBundleFormat"),
        .bump(41, 2678, "pocketPlacementBundleFormat"),
        .bump(42, 2797, "dragLookBundleFormat"),
        .bump(43, 2978, "pocketVisibilityBundleFormat"),
        .bump(44, 1871),
        .bump(45, 3199),
        .bump(46, 3236),
        .bump(47, 3237),
        .bump(48, 3246, "lensFadeBundleFormat"),
        .bump(49, 3254, "paceAbsenceBundleFormat"),
        .bump(50, 1873),
        .bump(51, 1873, "longSwipesBundleFormat"),
        .bump(52, 3409, "handleStampBundleFormat"),
        .bump(53, 3535, "layerGesturesBundleFormat"),
        .bump(54, 3647, "numberedPinsBundleFormat"),
        .bump(55, 3478),
        .bump(56, 3647, "numberedSplitsBundleFormat"),
        .bump(57, 3647, "numberedBarMapsBundleFormat"),
        .bump(58, 3648, "defaultFlagBundleFormat"),
        .bump(59, 3644, "slotCountsBundleFormat"),
        .bump(60, 3644),
        .bump(61, 3805, "planOwedBundleFormat"),
        .bump(62, 3810, "planCrossedBundleFormat"),
        .bump(63, 3927, "lookNamesBundleFormat"),
        .bump(64, 4080, "kiwiOS09BorderBundleFormat"),
        .bump(65, 4090, "lookColorsBundleFormat"),
        .bump(66, 4233, "desktopReachBundleFormat"),
        .bump(67, 4527),
    ]
}
