import Foundation

/// A press's Lua call scope for KeybindingManager (#184): the one
/// place `isFiring` is raised.
extension KeybindingManager {
    /// Runs `ref` inside a fire's scope (#184): the one place
    /// `isFiring` is raised for a press. The error a failing call
    /// returns, nil for none. `combo` is the chord pressed, nil for
    /// a sequence's end key.
    func call(ref: Int32, combo: KeyCombo? = nil) -> LuaError? {
        guard let lua else { return nil }
        let outer = (isFiring, firingCombo)
        (isFiring, firingCombo) = (true, combo)
        defer { (isFiring, firingCombo) = outer }
        let result = lua.call(ref: ref, as: .userAct)
        if case .failure(let error) = result { return error }
        return nil
    }

    #if DEBUG
        /// Test-only: runs `body` inside a fire's scope (#804), as
        /// a press of `combo` would.
        func simulatingFire(
            of combo: KeyCombo? = nil,
            _ body: () -> Void
        ) {
            let outer = (isFiring, firingCombo)
            (isFiring, firingCombo) = (true, combo)
            defer { (isFiring, firingCombo) = outer }
            body()
        }
    #endif
}
