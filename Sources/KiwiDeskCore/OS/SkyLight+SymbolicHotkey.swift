import CoreGraphics

/// macOS's own keyboard shortcuts by symbolic hotkey id, for the
/// "Switch to Desktop N" rows `DesktopKeyPress` presses where the
/// Desktop bridge is refused (#3931).
extension SkyLight {
    typealias IsSymbolicHotkeyEnabledFn =
        @convention(c) (Int32) -> Bool
    typealias SetSymbolicHotkeyEnabledFn =
        @convention(c) (Int32, Bool) -> CGError
    typealias GetSymbolicHotkeyValueFn =
        @convention(c) (
            Int32,
            UnsafeMutablePointer<UInt16>,
            UnsafeMutablePointer<UInt16>,
            UnsafeMutablePointer<UInt32>
        ) -> CGError

    static let isSymbolicHotkeyEnabledSymbol = symbol(
        "SLSIsSymbolicHotKeyEnabled",
        as: IsSymbolicHotkeyEnabledFn.self
    )
    static let setSymbolicHotkeyEnabledSymbol = symbol(
        "SLSSetSymbolicHotKeyEnabled",
        as: SetSymbolicHotkeyEnabledFn.self
    )
    static let getSymbolicHotkeyValueSymbol = symbol(
        "SLSGetSymbolicHotKeyValue",
        as: GetSymbolicHotkeyValueFn.self
    )

    /// Whether all three calls resolved; a press needs each.
    static var drivesSymbolicHotkeys: Bool {
        isSymbolicHotkeyEnabledSymbol.function != nil
            && setSymbolicHotkeyEnabledSymbol.function != nil
            && getSymbolicHotkeyValueSymbol.function != nil
    }

    /// Whether macOS listens for hotkey `id`, nil with no answer.
    static func symbolicHotkeyEnabled(_ id: Int32) -> Bool? {
        isSymbolicHotkeyEnabledSymbol.function.map { $0(id) }
    }

    /// Hotkey `id`'s key code and modifier flags, nil with no answer.
    static func symbolicHotkeyChord(
        _ id: Int32
    ) -> (key: UInt16, flags: UInt32)? {
        guard let read = getSymbolicHotkeyValueSymbol.function
        else { return nil }
        var character: UInt16 = 0
        var key: UInt16 = 0
        var flags: UInt32 = 0
        guard read(id, &character, &key, &flags) == .success
        else { return nil }
        return (key, flags)
    }

    /// True where macOS took the change.
    static func setSymbolicHotkey(_ id: Int32, enabled: Bool) -> Bool {
        setSymbolicHotkeyEnabledSymbol.function?(id, enabled) == .success
    }
}
