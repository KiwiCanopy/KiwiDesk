import AppKit

/// Each App Bar item's `BarVisibility` (#2234), read from the frames
/// the layout issues and the order KiwiDesk intends — no
/// WindowServer read on the bar's refresh path. The rulings are the
/// owner's (2026-10-15, 2026-10-18) and live in the issue.
extension KiwiCore {
    /// Where a window sits and the rect it was judged on: a tile's
    /// placed frame, a float's `wouldBeFrame(of:)`.
    struct WindowPlacement: Equatable {
        var visibility: BarVisibility
        var frame: CGRect?
    }

    /// The App Bar's verdicts, through the one placement read.
    func appBarVisibility(
        of space: Space,
        floats: [WindowID]
    ) -> [WindowID: BarVisibility] {
        windowPlacements(of: space, floats: floats).mapValues(\.visibility)
    }

    /// The verdict per window of `space`'s tiled members and
    /// `floats` — the App Bar's, and `list_windows`' for every
    /// layout (#2492; bars-app-bar-row.md ▸ the verdict has a
    /// second reader). A tile named in `floats` is judged as a float,
    /// which is how a floating-mode Space's members are. Monocle
    /// shows one tile: the one its layout put in front is lit, the
    /// rest hidden. In the other non-scrolling layouts a tile
    /// another tile overlaps — a pile, an inward floor — reads
    /// covered unless it is the front one, since their order is
    /// not known. A scrolling tile is judged
    /// from the layout's frames — cut by the screen's edge, or
    /// stacked behind the tiles the scrolling raise order puts over
    /// it, the window in front on top — and no float counts against
    /// a tile. A float is lit unless the screen's edge cuts it
    /// (hidden) or the focused window, which sits above every float,
    /// covers it (hidden, or partly with no side).
    func windowPlacements(
        of space: Space,
        floats: [WindowID]
    ) -> [WindowID: WindowPlacement] {
        guard let screen = TilingEngine.screen(for: space.id, in: state)
        else { return [:] }
        let bounds = tiler.layoutBounds(on: screen, for: space)
        let laid = tiler.placedFrames(of: space, on: screen, state: state)
        // A Space with tiling off places no tile: every member is
        // judged as a float, from its own frame (#3008).
        let floats =
            state.placementMode(of: space) == .floating
            ? floats
                + state.effectiveTiledMembers(of: space).filter {
                    !floats.contains($0)
                }
            : floats
        let floating = Set(floats)
        let tiled = state.effectiveTiledMembers(of: space)
            .filter { !floating.contains($0) }
        let focus = appBarFocused(of: space)
        // The window the layout put in front — the focus, or
        // monocle's held member while a float holds it — or the
        // row's first, the fallback the scrolling restore takes.
        let front =
            (laid.front ?? focus).flatMap { tiled.firstIndex(of: $0) }
            ?? (tiled.isEmpty ? nil : 0)
        var placements = tileVerdicts(
            tiled,
            in: space,
            front: front,
            laid: laid
        ).mapValues { WindowPlacement(visibility: $0, frame: nil) }
        for id in tiled { placements[id]?.frame = laid.frames[id] }
        // Its own place while a Space not in use parks it (#4528).
        let floatFrame = { (id: WindowID) in
            self.state.windows[id].map(self.wouldBeFrame(of:))
        }
        // Only the system focus sits above the floats: a Space on
        // a screen that is not active has none (bars-areas.md ▸ barFocus).
        let systemFocus =
            space.id == state.workspaces.activeSpace ? focus : nil
        let focusFrame = systemFocus.flatMap {
            floats.contains($0) ? floatFrame($0) : laid.frames[$0]
        }
        for id in floats {
            let frame = floatFrame(id)
            placements[id] = WindowPlacement(
                visibility: BarVisibility.judgeFloat(
                    frame,
                    on: bounds,
                    under: id == systemFocus ? nil : focusFrame
                ),
                frame: frame
            )
        }
        return placements
    }

    private func tileVerdicts(
        _ tiled: [WindowID],
        in space: Space,
        front: Int?,
        laid: (
            frames: [WindowID: CGRect],
            front: WindowID?,
            usable: CGRect,
            parked: Set<WindowID>
        )
    ) -> [WindowID: BarVisibility] {
        var verdicts: [WindowID: BarVisibility] = [:]
        switch space.mode {
        case .scrolling: break
        case .monocle:
            for (index, id) in tiled.enumerated() {
                verdicts[id] = index == front ? .visible : .hidden
            }
            return verdicts
        default:
            // A run's hidden window waits parked off screen, and a
            // shown one is covered by no hidden window (#2235,
            // #2547).
            let hidden = tiler.runCovers[space.id]?.behind ?? [:]
            let first = front.map { tiled[$0] }
            for id in tiled {
                guard hidden[id] == nil else {
                    verdicts[id] = .hidden
                    continue
                }
                verdicts[id] = BarVisibility.judge(
                    laid.frames[id],
                    on: laid.usable,
                    above: id == first
                        ? []
                        : tiled.filter { $0 != id && hidden[$0] == nil }
                            .compactMap { laid.frames[$0] }
                )
            }
            return verdicts
        }
        let order =
            front.map {
                Self.scrollingRaiseOrder(tiled, focusIndex: $0) + [tiled[$0]]
            }?.filter { !laid.parked.contains($0) } ?? []
        let columns = ColumnCovers(
            ColumnID.columns(
                of: tiled.filter { !laid.parked.contains($0) },
                labels: space.sharedColumns
            ),
            frames: laid.frames
        )
        // Judged against the area the layout fills, so the row's
        // edge sliver measures as the sliver.
        for id in tiled {
            // A window its column hides waits parked (#4619).
            guard !laid.parked.contains(id) else {
                verdicts[id] = .hidden
                continue
            }
            let rank = order.firstIndex(of: id)
            let over = rank.map { order[($0 + 1)...] } ?? []
            verdicts[id] = BarVisibility.judge(
                laid.frames[id],
                on: laid.usable,
                above: columns.over(id, by: over)
            )
        }
        return verdicts
    }

    /// A float's own move or resize changes how the focused window
    /// covers it with no retile behind it, so a float an App Bar
    /// lists on a shown Space re-renders the bars, debounced like a
    /// title (`handleTitleChangedForBars`).
    func handleFloatGeometryForBars(_ id: WindowID) {
        guard appBarListsShownFloat(id) else { return }
        deferred.schedule(
            .barVisibilityRefresh,
            after: Self.barTitleRefreshDelay,
            maxWait: Self.barTitleRefreshMaxWait
        ) { [weak self] in
            self?.updateBars()
        }
    }

    /// Whether `id` is a float an App Bar lists on a Space a screen
    /// shows.
    func appBarListsShownFloat(_ id: WindowID) -> Bool {
        state.workspaces.visibleSpaces.contains { shownID in
            guard let space = state.workspaces[shownID],
                barHost(for: space, settings: tiler.settings) != nil
            else { return false }
            return appBarFloats(in: space).contains(id)
        }
    }
}
