import KiwiDeskCore

/// Why the Lineups card, or only its Add button, takes no edit
/// (#3821 rulings 8, 15).
struct LineupsGates {
    let guiManaged: Bool
    /// Whether the edit target has a layout for the connected
    /// screens (`SettingsModel.placementEditable`).
    let placementEditable: Bool
    /// How many areas the connected screens hold, and how many
    /// screens: two of one model and size read as one area.
    let areaCount: Int
    let screenCount: Int

    enum InertReason: Hashable, CaseIterable {
        /// `init.lua` declares the lineups: the card is read-only.
        case luaOwned
        /// The stored profile has no layout for the connected
        /// screens, so no Space has an area to be picked in.
        case noLayoutHere
        /// One area shows one Space: nothing to group.
        case oneArea
        /// Several screens, all alike, so no area tells them apart.
        case sameScreens
    }

    static let resolved: Set<SettingKey> = [.spaces(.lineups)]

    /// Why Add Lineup is greyed: any of them.
    func inertReason(for key: SettingKey) -> InertReason? {
        guard key == .spaces(.lineups) else {
            assertionFailure("LineupsGates does not own \(key.id)")
            return nil
        }
        if !guiManaged { return .luaOwned }
        if !placementEditable { return .noLayoutHere }
        return Self.areaReason(areas: areaCount, screens: screenCount)
    }

    /// Why the connected screens can show no lineup at all.
    static func areaReason(areas: Int, screens: Int) -> InertReason? {
        if areas >= 2 { return nil }
        return screens < 2 ? .oneArea : .sameScreens
    }

    /// Whether a listed lineup's name, icon, place and trash work: a
    /// lineup saved on two screens stays the user's on one.
    var editsList: Bool { guiManaged }

    /// Whether the cells and focus of a lineup for `count` screens
    /// are picked here: only the connected count's areas are known.
    func editsCells(count: Int, connected: Int) -> Bool {
        guiManaged && placementEditable && count == connected
    }
}

@MainActor
enum LineupsGateHelp {
    /// A link where the cause is set on another page: its prose
    /// carries `link`, `CrossReferenceRow.linkSlot` where the row
    /// draws the link itself.
    static func sentence(
        for reason: LineupsGates.InertReason,
        link: String = CrossReferenceRow.linkSlot
    ) -> String {
        switch reason {
        case .luaOwned:
            L(
                "lineups.gate.lua_owned",
                "Your configuration is written in init.lua, which "
                    + "defines the lineups itself."
            )
        case .noLayoutHere:
            L(
                "lineups.gate.no_layout",
                "This profile has no screen setup for the connected "
                    + "screens, so its Spaces have no area here."
            )
        case .oneArea:
            L(
                "lineups.gate.one_area",
                "A lineup needs at least two areas. Connect another "
                    + "screen, or split this one in %1$@.",
                link
            )
        case .sameScreens:
            L(
                "lineups.gate.same_screens",
                "KiwiDesk can't tell identical screens apart, so a "
                    + "lineup finds only one area here."
            )
        }
    }
}
