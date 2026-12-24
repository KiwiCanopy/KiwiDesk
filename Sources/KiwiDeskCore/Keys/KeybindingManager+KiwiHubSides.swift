import Foundation

/// The bindings that open KiwiHub, and the sides that are off
/// (#4166).
struct KiwiHubDoors {
    /// The structured bindings opening KiwiHub, by ref, each with
    /// the side it lands on. A `keys.bind` function is never among
    /// them: its action cannot be read.
    var refs: [Int32: KiwiHubSide] = [:]
    var off: Set<KiwiHubSide> = []

    func isShut(_ ref: Int32) -> Bool {
        refs[ref].map(off.contains) ?? false
    }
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
