import CoreGraphics

/// Presses ⌘V for a KiwiHub clipboard pick (#4167), by the recipe of
/// `DesktopKeyPress`: a private source, so a modifier the user still
/// holds does not join it, and its tag, so KiwiDesk's keyboard tap
/// passes it by.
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
        let events = DesktopKeyPress.events(for: shortcut())
        events.forEach { $0.post(tap: .cghidEventTap) }
        return !events.isEmpty
    }
}
