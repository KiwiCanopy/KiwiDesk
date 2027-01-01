import AppKit
import KiwiDeskCore

/// The Windows footer while letting go picks (#3964).
extension JumpFooter {
    /// The first hint: what ↩ does, or what letting go does.
    var pickHint: String {
        if let moreOpen { return JumpMoreText.footer(open: moreOpen) }
        if let release {
            return L(
                "jump.footer.release",
                "Let go of %1$@ to switch",
                release.glyphs
            )
        }
        return selectionOpens
            ? JumpAppText.footerOpen
            : L("jump.footer.jump", "%1$@ Jump", "↩")
    }

    /// Whether Tab under `held` presses the opener or its back form,
    /// as under Hyper it may, so it steps no side.
    func tabIsOpener(_ held: NSEvent.ModifierFlags) -> Bool {
        scope == .windows && lastAppCombo?.keyCode == UInt32(JumpKey.tab)
            && openerLit(held)
    }

    /// The back chord with the ✦ its opener holds.
    func drawn(_ back: KeyCombo) -> KeyCombo {
        guard lastAppCombo?.modifiers.contains(.hyper) == true else {
            return back
        }
        return KeyCombo(
            keyCode: back.keyCode,
            modifiers: back.modifiers.union(.hyper)
        )
    }
}
