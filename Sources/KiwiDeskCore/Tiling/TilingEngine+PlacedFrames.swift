import AppKit
import CoreGraphics

/// The two frame sets a pass produces (#934): the SLOTS, which
/// every reader classifies against, and the frames the retile
/// ISSUES, where a bsp or stack slot under a learned floor is
/// placed inward. Split from `TilingEngine+Layout.swift` at the
/// file ceiling.
extension TilingEngine {
    /// The frames the retile issues: `calculatedFrames` with the
    /// split layouts' floor residue placed by the one
    /// `SplitOverflow.placed` post-pass and a maximized window
    /// filling its screen (#2448). A reader that acts on
    /// where a window IS takes this; one that CLASSIFIES slots
    /// keeps `calculatedFrames` — `FrameSetReaderCensusTests` is
    /// the register, state-and-layout-plates.md the argument (#934).
    /// `recording: false` is a what-if reading over a state that
    /// is not live (#1869): the monocle hold the layout input
    /// records is put back, so the live engine is left as found.
    /// `recordingCovers` is the retile's own call (#2235): it files
    /// what each scrolled run draws in `runCovers`.
    func placedFrames(
        state: StateCoordinator,
        recording: Bool = true,
        recordingCovers: Bool = false
    ) -> [WindowID: CGRect] {
        guard !recording else {
            return visibleFrames(
                state: state,
                placed: true,
                recordingCovers: recordingCovers
            )
        }
        let held = monocleShownMembers
        defer { monocleShownMembers = held }
        return visibleFrames(state: state, placed: true)
    }

    /// One loop for both sets: every visible space laid out on
    /// its own screen, unioned.
    func visibleFrames(
        state: StateCoordinator,
        placed: Bool,
        recordingCovers: Bool = false
    ) -> [WindowID: CGRect] {
        var frames: [WindowID: CGRect] = [:]
        var platingSeen: Set<WindowID> = []
        for placement in visiblePlacements(state: state) {
            let input = layoutInput(
                state: state,
                space: placement.space,
                screen: placement.screen
            )
            // One cover per space: the record and the hidden
            // windows' slots read the same value. A placed pass
            // the inward post-pass moves owes it, whatever layout
            // scrolls (#2541).
            let plated = CellPlates.applies(to: input.space.mode)
            let cover =
                recordingCovers || placed && plated
                ? Self.cover(of: input) : nil
            if recordingCovers { runCovers[input.space.id] = cover }
            var computed = laidOut(
                input,
                placed: placed,
                cover: cover,
                plates: recordingCovers
                    ? { self.cellPlates[input.space.id] = $0 } : nil
            )
            if recordingCovers, plated {
                platingSeen.formUnion(input.tiled)
                computed = holdingPlateMotion(
                    computed,
                    plates: cellPlates[input.space.id] ?? [:],
                    windows: input.tiled,
                    focused: input.context.plateOpener
                )
            }
            if placed {
                computed = issued(
                    computed,
                    input: input,
                    on: placement.screen,
                    state: state
                )
            }
            // Each visible space is a distinct space on a distinct
            // display, so their window sets are disjoint and the
            // union is lossless — the `new` tie-break never fires
            // in practice. It guards only the degenerate case of
            // the same space resolving onto two displays, which
            // `activeSpace(on:)` already self-heals against.
            frames.merge(computed) { _, new in new }
        }
        if recordingCovers { sweepPlates(keeping: platingSeen) }
        return frames
    }

    private static func cover(
        of input: (space: Space, tiled: [WindowID], context: LayoutContext)
    ) -> RunCover? {
        RunCover.of(
            space: input.space.id,
            mode: input.space.mode,
            tiled: input.tiled,
            in: input.context
        )
    }

    /// One space's frames from its layout input: the slots, or the
    /// issued frames with the split layouts' residue placed and
    /// their too-small cells plated (#3808). `cover` is that
    /// input's `RunCover.of`, read on a placed split-layout pass;
    /// `plates` receives the plated cells.
    private func laidOut(
        _ input: (space: Space, tiled: [WindowID], context: LayoutContext),
        placed: Bool,
        cover: RunCover?,
        plates: (([WindowID: CGRect]) -> Void)? = nil
    ) -> [WindowID: CGRect] {
        let slots = LayoutEngine.calculate(
            mode: input.space.mode,
            windows: input.tiled,
            context: input.context
        )
        guard placed else { return slots }
        assert(
            !SplitOverflow.movesInward(input.space.mode) || cover != nil,
            "a placed inward pass owes laidOut its cover"
        )
        var issued = SplitOverflow.placed(
            mode: input.space.mode,
            windows: input.tiled,
            frames: slots,
            context: input.context
        )
        // A run's parked window keeps its park: the inward pass
        // would pull it, an overhang outside the zone, back onto
        // the screen (#2235).
        if let cover {
            for id in cover.behind.keys { issued[id] = slots[id] }
        }
        guard CellPlates.applies(to: input.space.mode) else {
            return issued
        }
        // Plates read the cells, never the inward-moved frames.
        let resolved = CellPlates.resolve(
            slots: slots,
            issued: issued,
            windows: input.tiled,
            parked: cover.map { Set($0.behind.keys) } ?? [],
            context: input.context
        )
        plates?(resolved.plates)
        return resolved.frames
    }

    /// The issued set's post-passes over a placed layout, the one
    /// copy both `placedFrames` doors take: a bottom-left park at
    /// its drawn width (#2759), then a maximized window filling its
    /// screen (#2448).
    private func issued(
        _ laid: [WindowID: CGRect],
        input: (space: Space, tiled: [WindowID], context: LayoutContext),
        on screen: NSScreen,
        state: StateCoordinator
    ) -> [WindowID: CGRect] {
        fillingMaximized(
            parkingAtDrawnWidth(
                laid,
                state: state,
                in: input.context.parkBounds ?? input.context.bounds
            ),
            input: input,
            on: screen,
            state: state
        )
    }

    /// One space's issued frames on `screen`, the window its layout
    /// put in front, the area it fills and the windows it parks off
    /// the desk — a run's hidden members and Monocle's unshown ones
    /// — read without recording like
    /// `placedFrames(state:recording: false)`: the App Bar's
    /// visibility verdict (#2234), which needs only the Space its
    /// bar draws, and the look picker's card (#3719), which hands
    /// in the `settings` that card wears (nil reads the live ones).
    func placedFrames(
        of space: Space,
        on screen: NSScreen,
        state: StateCoordinator,
        settings: TilingSettings? = nil
    ) -> (
        frames: [WindowID: CGRect],
        front: WindowID?,
        usable: CGRect,
        parked: Set<WindowID>
    ) {
        let held = monocleShownMembers
        defer { monocleShownMembers = held }
        let input = layoutInput(
            state: state,
            space: space,
            screen: screen,
            settings: settings
        )
        let cover = Self.cover(of: input)
        return (
            issued(
                laidOut(input, placed: true, cover: cover),
                input: input,
                on: screen,
                state: state
            ),
            input.context.focused,
            input.context.usable,
            Self.parked(input, cover: cover)
        )
    }

    /// The windows `input`'s layout keeps off the desk: a run's
    /// hidden members, and every Monocle member but its shown one,
    /// parked or stacked beneath it.
    private static func parked(
        _ input: (space: Space, tiled: [WindowID], context: LayoutContext),
        cover: RunCover?
    ) -> Set<WindowID> {
        var parked: Set<WindowID> = cover.map { Set($0.behind.keys) } ?? []
        parked.formUnion(Self.platedParked(input, behind: parked))
        if input.space.mode == .monocle {
            let shown = MonocleLayout.shownMember(
                anchor: input.context.focused,
                of: input.tiled
            )
            parked.formUnion(input.tiled.filter { $0 != shown })
        }
        return parked
    }

    /// The windows `input`'s split layout parks under a plate
    /// (#3808): every plated cell's window but `plateOpener`,
    /// which opens. `behind` names what a run already parks.
    static func platedParked(
        _ input: (space: Space, tiled: [WindowID], context: LayoutContext),
        behind: Set<WindowID>
    ) -> Set<WindowID> {
        guard CellPlates.applies(to: input.space.mode) else { return [] }
        let slots = LayoutEngine.calculate(
            mode: input.space.mode,
            windows: input.tiled,
            context: input.context
        )
        var plated = Set(
            CellPlates.cells(
                slots: slots,
                windows: input.tiled,
                parked: behind,
                context: input.context
            ).keys
        )
        if let opener = input.context.plateOpener { plated.remove(opener) }
        return plated
    }
}
