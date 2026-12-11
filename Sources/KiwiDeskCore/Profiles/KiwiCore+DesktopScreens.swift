import Foundation

/// Which screen a Desktop lives on, by name (#1438) — the line
/// the Desktops card draws under each row, so a row says which
/// screen its Desktop is on.
///
/// The join is `displaysByUUID()`'s — the topology's
/// `displayUUID` against the attached displays.
extension KiwiCore {
    /// Each attached display's name by the UUID a topology
    /// reading names it with. A display the UUID symbol cannot
    /// name is absent, never blank.
    func screenNamesByUUID() -> [String: String] {
        displaysByUUID().mapValues(\.name)
    }

    /// The screen each present user Desktop lives on, under
    /// every key it answers to — the live row's line, read
    /// from the snapshot in hand rather than a record.
    public func desktopScreens(
        in snapshot: DesktopSnapshot
    ) -> [DesktopKey: String] {
        let names = screenNamesByUUID()
        var screens: [DesktopKey: String] = [:]
        for space in snapshot.spaces where space.isUser {
            guard let name = names[space.displayUUID] else {
                continue
            }
            for key in snapshot.keys(of: space.id) {
                screens[key] = name
            }
        }
        return screens
    }

    /// Whether this switch belongs to a secondary display: the
    /// authority is a live Desktop that did not move, and some
    /// display OTHER than the main one changed its Space.
    ///
    /// A pure decision, so it is assertable without a
    /// WindowServer (`SecondarySwitchTests`) — the arm it gates
    /// force-retiles, and a retile is only observable on a host
    /// with a screen.
    ///
    /// **`authority != nil` is the load-bearing clause.** A nil
    /// authority is satisfied by a main display on a
    /// fullscreen/system space AND by SkyLight being unavailable,
    /// which is the conflation #670 bans deciding on
    /// (state-and-layout.md: the fullscreen verdict is `isUser`,
    /// never the nil Desktop). Without it, a
    /// fullscreen main display took this arm and force-retiled
    /// where the pre-#888 handler — and `desktopSettle` —
    /// deliberately stand down, and a host without SkyLight
    /// force-retiled on every switch (review, 2026-08-18).
    static func isSecondarySwitch(
        authority: DesktopKey?,
        lastAuthority: DesktopKey?,
        changed: [String],
        mainUUID: String?
    ) -> Bool {
        guard let authority, authority == lastAuthority else {
            return false
        }
        return changed.contains { $0 != mainUUID }
    }
}
