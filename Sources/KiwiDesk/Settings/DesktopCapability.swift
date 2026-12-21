import KiwiDeskCore

/// What this Mac can do with Desktops (#4155), read from the core.
/// Settings holds one: its bridge and move rows are drawn exactly
/// where search offers them. `switch` gates search only.
struct DesktopCapability: Hashable {
    /// The Desktop bridge (#1145): its gated census rows.
    var drive: Bool
    /// A window can move to another Desktop (#3943).
    var move: Bool
    /// KiwiDesk can switch Desktops (#3931).
    var `switch`: Bool

    /// A Mac that can do nothing with Desktops.
    static let noDesktops = DesktopCapability(
        drive: false,
        move: false,
        switch: false
    )

    init(drive: Bool, move: Bool, switch: Bool) {
        self.drive = drive
        self.move = move
        self.switch = `switch`
    }

    @MainActor init(core: KiwiCore) {
        self.init(
            drive: core.canDriveDesktops,
            move: core.canMoveToDesktops,
            switch: core.canSwitchDesktops
        )
    }
}
