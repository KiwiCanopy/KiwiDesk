import KiwiDeskCore

/// The macOS Desktops one profile refresh reads from a single
/// `DesktopSnapshot` (#4010), published together as
/// `SettingsModel.desktops`.
struct DesktopTopology {
    /// Main screen user Desktops by Mission Control number (#888).
    var main: [Int] = []
    /// The Desktop the main screen is showing, as a key (#1147) —
    /// what the *current* badge is decided by. The number below
    /// cannot decide it: a dormant record and a live Desktop can
    /// carry the same one, and both rows then claim to be current
    /// (owner device QA, 2026-09-04).
    var currentKey: DesktopKey?
    /// Active native Space Mission Control number, or nil without SkyLight.
    var current: Int?
    /// Bindable user Desktops (`KiwiCore.bindableDesktops`, #888).
    var bindable: [Int] = []
    /// Each present Desktop's durable key by its Mission Control
    /// number (#1147), from the same snapshot as `main`; a number
    /// absent here names no Desktop, so its binding is dormant.
    var keys: [Int: DesktopKey] = [:]
    /// Every key the topology answers to (#1147) — Core's
    /// presence verdict as data.
    var presentKeys: Set<DesktopKey> = []
    /// Each present Desktop's screen name by key (#1438); a
    /// dormant row reads its record instead.
    var screens: [DesktopKey: String] = [:]
    /// Where each Desktop number a shortcut takes lands (#2792).
    var landings: [Int: ScreenLabel] = [:]
}

extension DesktopTopology {
    /// The topology `snapshot` shows. The GUI never mints (#1147):
    /// it reads the stamps the Core's own callers wrote, through the
    /// snapshot's own join rather than a second copy of it.
    @MainActor
    init(_ snapshot: DesktopSnapshot, core: KiwiCore) {
        self.init(
            main: snapshot.mainDisplayDesktops,
            currentKey: snapshot.mainCurrentKey,
            current: snapshot.authority,
            bindable: core.bindableDesktops(in: snapshot),
            keys: snapshot.keysByNumber,
            presentKeys: snapshot.presentKeys,
            screens: core.desktopScreens(in: snapshot),
            landings: core.desktopLandings(in: snapshot)
        )
    }
}
