import Foundation

extension Profile {
    /// Format version of the profile schema; 0 = unversioned
    /// legacy. The bump is what runs a step: `needsMigration`
    /// stops at the stamp, so a step reaching this shape owes one.
    public static let currentFormat = history.last!.format

    /// Every bump, oldest first (#4008).
    static let history: [FormatBump] = [
        .bump(1, 902),
        .bump(2, 1020),
        .bump(3, 1255),
        .bump(4, 1369, "glassFillProfileFormat"),
        .bump(5, 1354, "trackLiftProfileFormat"),
        .bump(6, 1530),
        .bump(7, 1393),
        .bump(8, 1517, "shelfProfileFormat"),
        // with #1621
        .bump(9, 1620, "overlayGlassProfileFormat"),
        .bump(10, 1674),
        .bump(11, 1731, "barEdgeProfileFormat"),
        .bump(12, 1528),
        .bump(13, 1752, "profileLookProfileFormat"),
        .bump(14, 1528),
        .bump(15, 1797, "spaceChordProfileFormat"),
        .bump(16, 1956),
        .bump(17, 1511),
        .bump(18, 2022),
        .bump(19, 1931),
        // withdrawn by #2228
        .bump(20, 2143),
        .bump(21, 2265),
        .bump(22, 2309),
        .bump(23, 2324, "profileIDProfileFormat"),
        .bump(24, 761),
        .bump(25, 2237),
        // #761's step for a file 25 stamped
        .bump(26, 761),
        .bump(27, 2460, "shortcutBaseProfileFormat"),
        // owner ruling 2026-10-21
        .bump(28, nil),
        .bump(29, 2235),
        .bump(30, 2493),
        .bump(31, 2446, "pocketChordProfileFormat"),
        .bump(32, 2678, "pocketPlacementProfileFormat"),
        .bump(33, 2797, "dragLookProfileFormat"),
        .bump(34, 2978),
        .bump(35, 1871),
        .bump(36, 3199),
        .bump(37, 3236),
        .bump(38, 3237),
        .bump(39, 1873),
        .bump(40, 1873),
        .bump(41, 3409, "handleStampProfileFormat"),
        .bump(42, 3535, "layerGesturesProfileFormat"),
        .bump(43, 3647, "numberedPinsProfileFormat"),
        .bump(44, 3647, "numberedSplitsProfileFormat"),
        .bump(45, 3647, "numberedBarMapsProfileFormat"),
        .bump(46, 3648, "defaultFlagProfileFormat"),
        .bump(47, 3644, "slotCountsProfileFormat"),
        .bump(48, 3805, "planOwedProfileFormat"),
        .bump(49, 3810, "planCrossedProfileFormat"),
        .bump(50, 3927, "lookNamesProfileFormat"),
        .bump(51, 4080, "kiwiOS09BorderProfileFormat"),
        .bump(52, 4090, "lookColorsProfileFormat"),
        .bump(53, 4233, "desktopReachProfileFormat"),
        .bump(54, 4527),
    ]

    /// Throws where `container`'s `format` is newer than this build
    /// reads; an absent one is 0.
    static func refuseNewerFormat(
        in container: KeyedDecodingContainer<CodingKeys>
    ) throws {
        let decoded =
            try container.decodeIfPresent(Int.self, forKey: .format) ?? 0
        guard decoded <= currentFormat else {
            throw DecodingError.dataCorruptedError(
                forKey: .format,
                in: container,
                debugDescription:
                    "profile format \(decoded) is newer "
                    + "than supported \(currentFormat)"
            )
        }
    }
}
