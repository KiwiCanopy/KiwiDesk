import AppKit

/// Shared panel creation and window level constants for bar overlays (#293).
public enum BarPanel {
    /// Window level where bar overlays render
    /// (`JumpPanelController`); the drag markers sit at window level
    /// beneath the dragged window instead (#2797).
    public static let level: NSWindow.Level = .floating
    /// Just below the shelf: above every window, under the bars
    /// and KiwiDesk's floating panels.
    public static let belowShelf = NSWindow.Level(rawValue: level.rawValue - 1)

    /// Window level one step above bars: modal onboarding overlays
    /// (#828), the hover peek, and the pocket's panels.
    public static let aboveLevel = NSWindow.Level(
        rawValue: level.rawValue + 1
    )

    /// The pocket's level, the section's and the handle's: above the
    /// shelf, so a click that fronts the shelf's panel never covers
    /// it (#2776).
    static let pocketLevel = aboveLevel

    /// Creates non-activating, transparent, all-spaces panel for bar overlays.
    @MainActor
    static func makeNonActivating() -> NSPanel {
        configure(
            NSPanel(
                contentRect: .zero,
                styleMask: styleMask,
                backing: .buffered,
                defer: true
            )
        )
    }

    /// The bar overlays' panel style.
    static let styleMask: NSWindow.StyleMask = [
        .borderless, .nonactivatingPanel,
    ]

    /// Makes `panel` a bar overlay's — a subclass's too.
    @MainActor
    static func configure<Panel: NSPanel>(_ panel: Panel) -> Panel {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = false
        // KiwiDesk is never the active app while a bar is used, and
        // the lineup cell names its lineup by tooltip (#4230).
        panel.allowsToolTipsWhenApplicationIsInactive = true
        panel.level = level
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        // .transient hides bars in Mission Control;
        // .canJoinAllSpaces spans Spaces.
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .transient,
            .fullScreenAuxiliary,
            .ignoresCycle,
        ]
        return panel
    }
}
