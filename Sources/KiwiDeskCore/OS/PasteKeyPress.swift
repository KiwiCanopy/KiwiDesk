import CoreGraphics

/// Presses ⌘V for a KiwiHub clipboard pick (#4167), through the
/// `KeyPoster` the Desktop shortcuts use.
@MainActor
enum PasteKeyPress {
    /// The V key of an ANSI keyboard, where no key types a "v".
    static let ansiV: UInt32 = 9

    /// ⌘V as the running keyboard layout has it: a fixed key code
    /// would press another letter on Dvorak.
    static func shortcut(
        typing: (String) -> UInt32? = LayoutKeyGlyph.commandKeyCode(for:)
    ) -> DesktopKeyPress.Shortcut {
        DesktopKeyPress.Shortcut(
            isOn: true,
            key: UInt16(clamping: typing("v") ?? ansiV),
            flags: UInt32(CGEventFlags.maskCommand.rawValue)
        )
    }

    static func press() -> Bool {
        KeyPoster().press(shortcut())
    }
}
