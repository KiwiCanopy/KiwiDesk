import Foundation

/// Small read-only accessors split out of `KiwiCore.swift` to
/// keep that file under the size ceiling (AGENTS.md §2) — the
/// flat window/space state reads, plus the computed config/IPC
/// path (`configURL`) the same ceiling pushed out.
extension KiwiCore {
    /// How far the boot has got (#802) — read by the status
    /// mark, the quick menu's count row and the tour's grant
    /// step. `onBootPhaseChange` is the push half; both answer
    /// off the one `BootRun`, so a surface reading late and one
    /// listening cannot disagree.
    public var bootPhase: BootPhase { boot.phase }

    public var onBootPhaseChange: @MainActor (BootPhase) -> Void {
        get { boot.onPhaseChange }
        set { boot.onPhaseChange = newValue }
    }

    /// A restart restore's progress (#2133), the slow-boot
    /// notice's second line; pushed from the cross-session match.
    public var restorePhase: RestorePhase { boot.restore }

    public var onRestorePhaseChange: @MainActor (RestorePhase) -> Void {
        get { boot.onRestoreChange }
        set { boot.onRestoreChange = newValue }
    }

    /// The menu bar item's layer and Space mark (#1413), pushed
    /// off the Space Bar's refresh; stored on the manager since
    /// `KiwiCore.swift` sits at the ceiling, forwarded so every
    /// Core→GUI seam keeps one shape.
    public var onStatusSpaceMarkChange: @MainActor (StatusSpaceMark) -> Void
    {
        get { spaceBars.onStatusMarkChange }
        set { spaceBars.onStatusMarkChange = newValue }
    }

    /// The live Spaces the profile does not hold (#1790), pushed off
    /// the bar's refresh like the status mark.
    public var onLiveOnlySpacesChange: @MainActor ([LiveOnlySpace]) -> Void
    {
        get { spaceBars.onLiveOnlyChange }
        set { spaceBars.onLiveOnlyChange = newValue }
    }

    /// The live settings after a write that changed them, by any
    /// door — a command, Lua, a profile apply (#2604). One slot:
    /// the app assigns it once and fans it out to its readers.
    public var onSettingsChange: @MainActor (TilingSettings) -> Void {
        get { tiler.onSettingsChange }
        set { tiler.onSettingsChange = newValue }
    }

    public var activeSpace: Space? {
        state.workspaces.activeSpace.flatMap {
            state.workspaces[$0]
        }
    }

    /// The window nearly every implicit-focused command acts on,
    /// and the one the #292 preflight guard vets: the focus ANCHOR
    /// of the active space, not its `space.focused` slot. (`resize`
    /// is the exception — it keeps the local slot to avoid
    /// orphaning id-keyed per-space weights; see `KiwiCore.resize`.)
    /// A
    /// sticky traveler — tiled (#431/#435) or floating (#416) —
    /// can hold the OS focus yet never occupy that
    /// membership-guarded slot, so reading `space.focused` would
    /// target — and let the guard vet — the stale local window
    /// rather than the traveler the user sees focused. Identical
    /// to `space.focused` whenever no traveler is frontmost, so
    /// the common path is unchanged.
    public var focusedWindowID: WindowID? {
        activeSpace.flatMap { state.focusAnchor(of: $0) }
    }

    /// Whether this macOS lets KiwiDesk use the Desktop bridge — the
    /// capability behind every carry, hop and stamp (#884). A switch
    /// asks `canSwitchDesktops`, a move `canMoveToDesktops`.
    ///
    /// The ONE reader of the bridge's availability outside the
    /// verbs themselves, and the structure a GUI gate consumes:
    /// Core answers the fact, the GUI writes the sentence (#96).
    /// False has one meaning — this macOS does not let KiwiDesk
    /// use the window-management bridge, absent or refused
    /// (#3931) — so a Bool carries the whole verdict and needs
    /// no reason enum beside it.
    ///
    /// **A false HIDES rather than greys, and that is a third
    /// case gui.md does not cover.** Its two are a control that
    /// would work in another mode (grey — switch that on and I
    /// act) and an affordance for a channel that does not exist
    /// yet (remove — the shape makes a promise dimming cannot
    /// revoke). This is neither: the capability is absent on
    /// THIS Mac and no setting or mode reaches
    /// it, so a greyed row would invite an action that has no
    /// path at all. Do not read this as licence to grey the
    /// Desktop surfaces — a row DIMS for a different reason one
    /// level down, when the bridge is present and that Desktop's
    /// screen is merely unplugged, which is the ordinary
    /// grey-don't-hide case. `docs/design-decisions.md` ▸ *an
    /// absent capability is not a greyed one* owns the ruling.
    public var canDriveDesktops: Bool { WMBridge.isAvailable }

    /// Whether KiwiDesk can switch Desktops: over the bridge, else
    /// by pressing macOS's own shortcut (#3931). Whether it can
    /// move a window between them is `canMoveToDesktops`.
    public var canSwitchDesktops: Bool {
        canDriveDesktops || desktopMemory.keyPress.isAvailable()
    }

    /// The Desktops a keybinding may switch to, in one reading:
    /// every user Desktop's Mission Control number, or NONE
    /// where KiwiDesk cannot switch Desktops. By key, macOS's own
    /// shortcuts bound the list. A surface offering a
    /// MOVE to one asks `canMoveToDesktops` too.
    ///
    /// One accessor rather than a capability Bool and a list
    /// beside it, because two surfaces render Desktop rows (the
    /// Shortcuts editor and the ⌃⌥K panel) and each combining
    /// the pair for itself is how they come to disagree about
    /// whether to offer any. Every user Desktop, not the main
    /// screen's: a verb acts on the screen the Desktop lives on
    /// (`userDesktops` argues the split).
    ///
    /// A FUNC taking the snapshot, deliberately, and there is
    /// no no-argument twin: the convenience form would be a
    /// property performing a whole `allSpaces()` enumeration
    /// plus the bridge probe, callable from a SwiftUI `body`
    /// with nothing scanning for it — the shape
    /// `os-private-apis-bridge.md` bans for a bridge consumer, and the
    /// reason `SpaceTopology.activeDesktopNumber()` is a func
    /// too. A caller holding no snapshot takes one by name, so
    /// the cost is written where it is paid.
    public func bindableDesktops(
        in snapshot: DesktopSnapshot
    ) -> [Int] {
        guard canSwitchDesktops else { return [] }
        guard !canDriveDesktops else { return snapshot.userDesktops }
        return snapshot.userDesktops.filter {
            $0 <= DesktopKeyPress.lastNumber
        }
    }

    /// This core's Desktop reading, a whole Space enumeration per
    /// call: the GUI's one door to the topology (#4171), which a
    /// test pins per core.
    public func desktopReading() -> DesktopSnapshot {
        desktopMemory.readDesktops()
    }

    /// Every attached display by the SkyLight UUID a topology
    /// reading names it with, through
    /// `DesktopMemory.readDisplayUUID` (#3442).
    /// A display the UUID symbol cannot name is absent.
    func displaysByUUID() -> [String: Display] {
        var out: [String: Display] = [:]
        for display in state.workspaces.allDisplays {
            guard let uuid = desktopMemory.readDisplayUUID(display.id)
            else { continue }
            out[uuid] = display
        }
        return out
    }

    /// The KiwiDesk display a SkyLight display UUID names, or
    /// nil when no attached display matches (the topology moved
    /// under a snapshot, or the UUID symbol is unavailable).
    func display(forUUID uuid: String?) -> DisplayID? {
        guard let uuid else { return nil }
        return displaysByUUID()[uuid]?.id
    }

    public var focusedWindow: ManagedWindow? {
        focusedWindowID.flatMap { state.windows[$0] }
    }

    /// Read-only profile-name availability — the queryable
    /// home of the case-insensitive collision rule (profile
    /// files live on case-insensitive APFS). GUI consumers ask
    /// here; `ProfilesSection.canRename` keeps the one
    /// sanctioned optimistic mirror (review 2026-07), every
    /// further consumer uses this query instead of a copy.
    public func isProfileNameFree(_ name: String) -> Bool {
        !profiles.list().contains {
            $0.caseInsensitiveCompare(name) == .orderedSame
        }
    }

    public var configURL: URL {
        configDirectory.appendingPathComponent("init.lua")
    }
}
