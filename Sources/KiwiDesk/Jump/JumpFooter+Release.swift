import KiwiDeskCore

/// The Windows footer while letting go picks (#3964).
extension JumpFooter {
    /// The first hint: what ↩ does, or what letting go does.
    var pickHint: String {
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

    /// Whether Hyper is down, as far as the panel is told: from the
    /// opening until it is let go.
    var hyperHeld: Bool { release?.hyper == true }

    /// Whether ⇥ is the opener's own key now, so it steps no side.
    var tabIsOpener: Bool {
        hyperHeld && lastAppCombo?.keyCode == UInt32(JumpKey.tab)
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
