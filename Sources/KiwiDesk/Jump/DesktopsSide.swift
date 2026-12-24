import AppKit
import KiwiDeskCore

/// The Desktops side while it is open: its reading and selection,
/// its windows' app icons, and the refusal the footer shows until
/// the next input with what swells for a beat (#1229, #3170).
struct DesktopsSide {
    var state: DesktopsState
    var icons: [pid_t: NSImage] = [:]
    var refusal: String?
    var swell: DesktopsSwell?
    /// A reading a carry put off, paid as it ends.
    var owesRead = false
}

/// What the Desktops side reaches outside the panel; the controller
/// wires them (`JumpPanelController+Desktops.swift`).
struct DesktopsDoors {
    /// Reads the desk now.
    var load: () -> DesktopOverview = {
        DesktopOverview(screens: [], yours: nil)
    }
    /// Runs a pick; the panel closes first.
    var act: (DesktopsAction) -> Void = { _ in }
    /// ⌘, there: Settings ▸ Profiles, whose card binds Desktops.
    var openSettings: () -> Void = {}
}
