import AppKit

/// Whether Liquid Glass may be DRAWN right now, as opposed to
/// stored: the platform has it and macOS's Reduce transparency is
/// off (#1374, bars-glass-gate.md). The one Core
/// reader of that setting; the stored `liquid_glass` never moves.
@MainActor
public enum LiquidGlassGate {
    #if DEBUG
        /// Test seam over the OS read; nil reads the machine. A
        /// fixture only ever pins it off: every parallel suite reads
        /// it, and a clear or a restore hands a neighbour the
        /// machine's setting (`GlassGatePinTests`).
        static var override: (() -> Bool)?

        /// A test's own Reduce transparency; wins over `override`.
        @TaskLocal static var reducePin: Bool?

        /// A test's own Increase Contrast; nil reads the machine.
        @TaskLocal static var contrastPin: Bool?

        /// Runs `body` with the reads pinned for this task only, so
        /// a suite beside it never sees the pin. Read inside `body`
        /// or a `Task` it starts: a GCD block, timer, display-link
        /// tick or deferred draw reads `override`. nil keeps the pin
        /// already in force.
        static func pinning<T>(
            reduce: Bool? = nil,
            contrast: Bool? = nil,
            _ body: () throws -> T
        ) rethrows -> T {
            try $reducePin.withValue(reduce ?? reducePin) {
                try $contrastPin.withValue(
                    contrast ?? contrastPin,
                    operation: body
                )
            }
        }

        /// `pinning` across awaits.
        static func pinning<T>(
            reduce: Bool? = nil,
            contrast: Bool? = nil,
            _ body: () async throws -> T
        ) async rethrows -> T {
            try await $reducePin.withValue(reduce ?? reducePin) {
                try await $contrastPin.withValue(
                    contrast ?? contrastPin,
                    operation: body
                )
            }
        }
    #endif

    public static var reducesTransparency: Bool {
        #if DEBUG
            if let reducePin { return reducePin }
            if let override { return override() }
        #endif
        return NSWorkspace.shared
            .accessibilityDisplayShouldReduceTransparency
    }

    /// macOS's Increase Contrast: a reading surface's fade then
    /// holds the bars' own ink floor (#2569 ▸ Ruling).
    public static var increasesContrast: Bool {
        #if DEBUG
            if let contrastPin { return contrastPin }
        #endif
        return NSWorkspace.shared
            .accessibilityDisplayShouldIncreaseContrast
    }

    /// Platform glass, and transparency not reduced.
    static var drawsGlass: Bool {
        AppBarStyle.glassAvailable && !reducesTransparency
    }

    /// The style a bar renders: the stored one, glass stood down
    /// and both fills at full alpha while transparency is reduced
    /// — the setting asks for opaque backgrounds.
    static func rendered(_ style: AppBarLook) -> AppBarLook {
        var copy = style
        copy.shelf = rendered(style.shelf)
        return copy
    }

    static func rendered(_ style: SpaceBarLook) -> SpaceBarLook {
        var copy = style
        copy.shelf = rendered(style.shelf)
        return copy
    }

    /// The shelf as drawn: every field the stand-down touches is
    /// the shelf's (#1517), so the looks' overloads route here and
    /// the list has one copy.
    static func rendered(_ shelf: KiwiShelf) -> KiwiShelf {
        reducesTransparency ? flat(shelf) : shelf
    }

    /// `shelf` with a solid Fill for its glass: while transparency is
    /// reduced, and in a still picture, which has nothing behind it to
    /// blur (#4528). Every field that touches, in one place.
    static func flat(_ shelf: KiwiShelf) -> KiwiShelf {
        var copy = shelf
        copy.liquidGlass = false
        copy.fillColor = opaque(shelf.fillColor)
        copy.hoverFillColor = opaque(shelf.hoverFillColor)
        return copy
    }

    /// A surface's stored glass leaf as drawn — the drag ghost's and
    /// the sticky mark's (#1620/#1621): off while transparency is
    /// reduced. The mark's stood-down look is never made opaque; the
    /// ghost's takes `panelGround` as the plates do
    /// (design-decisions ▸ Reduce transparency).
    static func rendered(glass stored: Bool) -> Bool {
        stored && drawsGlass
    }

    /// The ground KiwiHub's Core plates draw on (#2569): the
    /// shelf's answer, handed `glass` — the surface's own stored
    /// glass leaf, already through `rendered(glass:)` — and this
    /// gate's own read of Reduce transparency. Its `.frost` is the
    /// Fill over a plate's material.
    static func panelGround(
        _ shelf: KiwiShelf,
        glass: Bool
    ) -> PanelGround {
        shelf.panelGround(
            glassDrawn: glass,
            reduceTransparency: reducesTransparency
        )
    }

    /// KiwiVision's stored blur as drawn (#2103): off while
    /// transparency is reduced, the dim staying. Platform glass is
    /// not asked — the plate draws `hud` where glass cannot.
    static func rendered(blur stored: Bool) -> Bool {
        stored && !reducesTransparency
    }

    /// A Fill at full alpha, keeping its hue. A fully transparent
    /// Fill stays so: it asked for no plate, and none is opaque.
    static func opaque(_ hex: String) -> String {
        guard let rgba = HexColor.parse(hex), rgba.alpha > 0
        else { return hex }
        let digits = hex.hasPrefix("#") ? hex.dropFirst() : hex[...]
        return "#" + digits.prefix(6)
    }

    /// Fires `onChange` on the main actor whenever the
    /// accessibility display options move; the caller owns the
    /// token.
    public static func observe(
        _ onChange: @escaping @MainActor () -> Void
    ) -> NSObjectProtocol {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace
                .accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { onChange() }
        }
    }
}
