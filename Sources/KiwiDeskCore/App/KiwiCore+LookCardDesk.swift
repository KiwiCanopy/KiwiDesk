import AppKit

/// The focused Space's desk as one look picker card draws it
/// (#3719): its real windows placed by the engine's own pass with
/// that card's look. Frames are AX coordinates (y grows down).
public struct LookCardDesk: Sendable, Equatable {
    public struct Window: Sendable, Equatable {
        public let id: WindowID
        public let frame: CGRect
        public let focused: Bool
        public let floating: Bool
        /// The owning app's localized name, never the window title.
        public let appName: String
        /// The owning app's bundle id, whose icon leads the title
        /// strip (#3769); nil where none is known.
        public let bundleID: String?

        public init(
            id: WindowID,
            frame: CGRect,
            focused: Bool,
            floating: Bool,
            appName: String,
            bundleID: String? = nil
        ) {
            self.bundleID = bundleID
            self.id = id
            self.frame = frame
            self.focused = focused
            self.floating = floating
            self.appName = appName
        }
    }

    /// The screen below the menu bar: the rect the card maps.
    public let screen: CGRect
    /// The layout region the look's bars leave, before gaps
    /// (`layoutBounds`); a full Monocle follow lays out past it.
    public let region: CGRect
    /// Back to front: the tiles in row order, then the floats, the
    /// focused window last.
    public let windows: [Window]

    public init(screen: CGRect, region: CGRect, windows: [Window]) {
        self.screen = screen
        self.region = region
        self.windows = windows
    }
}

extension KiwiCore {
    /// The focused Space wearing `settings`, read once per card
    /// when the picker opens. A what-if pass: it records nothing
    /// and never swaps `tiler.settings`, whose hooks would retile
    /// the desk. Tiles take the issued frames less the windows the
    /// layout parks; floats keep their own frames, the one the App
    /// Bar judges, since a look moves none. Nil without a focused
    /// Space or a screen.
    public func lookCardDesk(
        wearing settings: TilingSettings
    ) -> LookCardDesk? {
        guard let stored = activeSpace,
            let screen = TilingEngine.screen(for: stored.id, in: state)
        else { return nil }
        var space = stored
        space.mode = state.placementMode(of: stored)
        let laid = tiler.placedFrames(
            of: stored,
            on: screen,
            state: state,
            settings: settings
        )
        // A Space with tiling off places no tile (#3008).
        let floats =
            space.mode == .floating
            ? state.effectiveTiledMembers(of: stored)
                + appBarFloats(in: stored)
            : appBarFloats(in: stored)
        let floating = Set(floats)
        let tiles = state.effectiveTiledMembers(of: stored).filter {
            !floating.contains($0) && !laid.parked.contains($0)
        }
        let focus = appBarFocused(of: stored)
        let placed =
            tiles.compactMap { id in
                laid.frames[id].map { (id, $0, false) }
            }
            + floats.compactMap { id in
                (tiler.commandedFrame(of: id) ?? state.windows[id]?.frame)
                    .map { (id, $0, true) }
            }
        let windows = placed.compactMap { id, frame, float in
            state.windows[id].map {
                LookCardDesk.Window(
                    id: id,
                    frame: frame,
                    focused: id == focus,
                    floating: float,
                    appName: $0.appName,
                    bundleID: $0.appBundleID
                )
            }
        }
        return LookCardDesk(
            screen: Self.belowMenuBar(
                tiler.screenFrameAX(screen),
                visible: tiler.visibleBounds(screen)
            ),
            region: tiler.layoutBounds(
                on: screen,
                for: space,
                settings: settings
            ),
            windows: windows.filter { !$0.focused }
                + windows.filter(\.focused)
        )
    }

    /// `whole` with the band above `visible` taken off its top:
    /// the rect a look card maps, its desk and its shelf alike.
    static func belowMenuBar(
        _ whole: CGRect,
        visible: CGRect
    ) -> CGRect {
        let top = min(max(visible.minY, whole.minY), whole.maxY)
        return CGRect(
            x: whole.minX,
            y: top,
            width: whole.width,
            height: whole.maxY - top
        )
    }
}
