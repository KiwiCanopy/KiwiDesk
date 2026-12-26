import Foundation

/// What a binding that opens KiwiHub does (#4166).
struct KiwiHubDoor: Equatable, Sendable {
    /// The side it lands on, the last-app opener counted as Windows.
    let side: KiwiHubSide
    /// Whether it runs a side's own Lua rather than the last-app
    /// opener's: only such a tap fires under KiwiHub (#1229).
    let opensSide: Bool

    /// nil where `lua` opens nothing of KiwiHub's.
    init?(lua: String) {
        guard let side = KiwiHubSide(openedBy: lua) else { return nil }
        self.side = side
        opensSide = KiwiHubSide(boundLua: lua) != nil
    }
}

/// The bindings that open KiwiHub, and the sides that are off
/// (#4166).
struct KiwiHubDoors {
    /// The structured bindings opening KiwiHub, by ref; set by
    /// `replaceLayers`, pruned by `releaseBinding`. A `keys.bind`
    /// function is never among them: its action cannot be read.
    var refs: [Int32: KiwiHubDoor] = [:]
    /// Clipboard from the start: a default install never changes its
    /// sides, and would hold ⌃⌥B with the history off (#4167).
    var off: Set<KiwiHubSide> = [.clipboard]

    func isShut(_ ref: Int32) -> Bool {
        refs[ref].map { off.contains($0.side) } ?? false
    }

    func opensSide(_ ref: Int32) -> Bool { refs[ref]?.opensSide ?? false }
}

extension KeybindingManager {
    /// The rows of `layer` KiwiDesk answers: an off side's chord goes
    /// back to macOS and other apps until the side is on (owner,
    /// 2026-12-25). `bindings(for:)` keeps every row, for what the
    /// layer declares.
    func answeredBindings(for layer: String) -> [KeyCombo: Int32] {
        bindings(for: layer).filter { !kiwiHubDoors.isShut($0.value) }
    }

    /// KiwiHub's sides changed: the running layer gives back or
    /// takes the chords that moved.
    func setKiwiHubSides(on sides: [KiwiHubSide]) {
        let off = Set(KiwiHubSide.allCases).subtracting(sides)
        guard kiwiHubDoors.off != off else { return }
        kiwiHubDoors.off = off
        activate(currentLayer)
    }
}
