@testable import KiwiDeskCore

/// Keeps what is registered with Carbon.
@MainActor
final class CountingRegistrar: HotkeyRegistrar {
    private(set) var live: [UInt32: KeyCombo] = [:]
    private var next: UInt32 = 1
    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        defer { next += 1 }
        live[next] = KeyCombo(keyCode: keyCode, modifiers: modifiers)
        return next
    }
    func unregister(id: UInt32) { live[id] = nil }
}

/// A manager whose taps are fakes, or refused while `grant` is
/// false.
@MainActor
final class MacOSChordRig {
    let registrar = CountingRegistrar()
    let manager: KeybindingManager
    var grant = true
    /// Spotlight's symbolic hotkey; nil reads as shipped, on.
    var spotlight: SymbolicHotkeyEntry?
    var taps: [FakeKeyboardTap] = []
    var rows: [SideTapRow] {
        guard let tap = taps.last, !tap.stopped else { return [] }
        return tap.rows
    }
    /// The unsided chords the live tap takes.
    var taken: Set<KeyCombo> {
        Set(
            rows.map {
                KeyCombo(
                    keyCode: $0.keyCode,
                    modifiers: $0.modifiers.unsided
                )
            }
        )
    }
    init() {
        manager = KeybindingManager(registrar: registrar)
        manager.onLog = { _ in }
        // As `KiwiCore.start()` leaves it.
        manager.macOSChords.yielded = false
        manager.readSymbolicHotkey = { [unowned self] in
            $0 == 64 ? spotlight : nil
        }
        manager.makeKeyboardTap = { [unowned self] consumers, fire, _ in
            guard grant else { return nil }
            let tap = FakeKeyboardTap(consumers, fire)
            taps.append(tap)
            return tap
        }
    }
}
