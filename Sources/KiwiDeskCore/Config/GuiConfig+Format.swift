import Foundation

extension GuiConfig {
    /// Format version of the gui.json schema; 0 = unversioned
    /// legacy. A key under `settings` is outside `CodingKeys`, so
    /// renaming it owes no bump here (#1020); `SetupBundle` cites
    /// this.
    public static let currentFormat = history.last!.format

    /// Every bump, oldest first (#4008).
    static let history: [FormatBump] = [
        .bump(1, 902),
        .bump(2, 1147),
        .bump(3, 1436),
        .bump(4, 1609),
        .bump(5, 1797, "spaceChordGuiFormat"),
        .bump(6, 1511),
        .bump(7, 2265),
        .bump(8, 2309),
        .bump(9, 2324),
        .bump(10, 2324),
        .bump(11, 2324),
        .bump(12, 2460, "shortcutBaseGuiFormat"),
        // owner ruling 2026-10-21
        .bump(13, nil),
        .bump(14, 2524),
        .bump(15, 2235),
        .bump(16, 2493),
        .bump(17, 2446, "pocketChordGuiFormat"),
        .bump(18, 2797, "dragLookGuiFormat"),
        .bump(19, 2978, "pocketVisibilityGuiFormat"),
        .bump(20, 1871),
        .bump(21, 3199),
        .bump(22, 3236),
        .bump(23, 3237),
        .bump(24, 3246, "lensFadeGuiFormat"),
        .bump(25, 3254, "paceAbsenceGuiFormat"),
        .bump(26, 1873),
        .bump(27, 1873, "longSwipesGuiFormat"),
        .bump(28, 3409, "handleStampGuiFormat"),
        .bump(29, 3535, "layerGesturesGuiFormat"),
        .bump(30, 3927, "lookNamesGuiFormat"),
        .bump(31, 4080, "kiwiOS09BorderGuiFormat"),
        .bump(32, 4090, "lookColorsGuiFormat"),
        .bump(33, 4527),
    ]
}
