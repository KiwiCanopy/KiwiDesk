import CoreGraphics

/// An id swap of a float with a tiled window trades places (#2887):
/// the float takes the slot and tiles, the tiled window floats at
/// the float's frame. `swapBlock` has passed the pair; a direction
/// swap never reaches here.
struct FloatTrade: Equatable {
    /// The side that floats now and tiles after.
    let float: WindowID
    /// The side that tiles now and floats after, at `frame`.
    let tiled: WindowID
    /// Where the float sits, as `make_tiled` files it: a maximized
    /// float's return frame, a parked one's stash capture, never
    /// its corner; nil where no frame could be read.
    let filed: StateCoordinator.FloatFrame?

    var frame: CGRect? { filed?.frame }
}

extension KiwiCore {
    /// The trade `a` and `b` owe, nil where neither floats (a slot
    /// trade). Read before anything moves, since a filing can
    /// disturb the stash the frame comes from.
    func floatTrade(_ a: WindowID, _ b: WindowID) -> FloatTrade? {
        let aFloats = isEffectiveFloatForPlacement(a)
        guard aFloats != isEffectiveFloatForPlacement(b) else {
            return nil
        }
        let (float, tiled) = aFloats ? (a, b) : (b, a)
        return FloatTrade(
            float: float,
            tiled: tiled,
            filed: tradedFrame(of: float)
        )
    }

    /// Where a float sits as it is traded, read once for its filing
    /// and its hand-over (#2887 ▸ Ruling 4): a maximized float's
    /// return frame, else a parked one's stash capture, the frame
    /// the restore will deliver, else `floatFrameToRemember`.
    private func tradedFrame(
        of id: WindowID
    ) -> StateCoordinator.FloatFrame? {
        // `floatFrameToRemember` answers a Maximize's return first.
        if state.maximizedFloatReturn[id] == nil,
            let pid = state.windows[id]?.pid,
            let capture = tiler.stashOriginal(id)
        {
            return .init(pid: pid, frame: capture)
        }
        return floatFrameToRemember(id)
    }

    /// The flags and frames the trade moves (#2887 ▸ Rulings 3, 4),
    /// written ahead of the slot trade: the float's frame filed as
    /// `make_tiled` files it, the tiled window's stale one dropped.
    /// The user float moves only off a flagged float; a
    /// floating-mode Space's member floats by its Space, so the
    /// Spaces decide (Ruling 5).
    func writeFloatTrade(_ trade: FloatTrade) {
        guard let float = state.windows[trade.float] else { return }
        if let filed = trade.filed {
            state.floatFrames[trade.float] = filed
        }
        state.floatFrames[trade.tiled] = nil
        guard float.isFloating else { return }
        writeFloatFlag(
            trade.float,
            false,
            reason: tileRefusal(of: trade.float)
        )
        writeFloatFlag(
            trade.tiled,
            true,
            reason: tileRefusal(of: trade.tiled)
        )
    }

    /// A trade within one Space: the pair swap indices, the float
    /// named as the pass's state change, and the new float placed
    /// at the frame outside it (#2676).
    func commitFloatTrade(
        _ trade: FloatTrade,
        in space: Space,
        focusing lead: WindowID?
    ) {
        writeFloatTrade(trade)
        commitSwap(
            trade.float,
            trade.tiled,
            in: space,
            stateChange: [trade.float]
        )
        if let frame = trade.frame {
            placeFloating(trade.tiled, at: frame)
        } else {
            // No frame to hand over: placed as a Float places it.
            placeFloating(trade.tiled, asStateChange: true)
        }
        if let lead { focusWindow(lead, warp: true) }
        raiseTradedFloat(trade)
    }

    /// The float tier lifted once over the tiled plane, so the new
    /// float never sits under it (#2887 ▸ Ruling 7), where it
    /// landed in the active Space; a follow's landing raises
    /// through `followSwitch`. It takes the focus's own raise
    /// doors, which owe it to the tiled plane's rest while tiles
    /// still move (#2284, #2985).
    func raiseTradedFloat(_ trade: FloatTrade) {
        guard
            state.workspaces.space(of: trade.tiled)
                == state.workspaces.activeSpace,
            let focus = focusedWindowID
        else { return }
        if !raiseFloatsForFocusedFloat() {
            raiseFloatsAbove(afterFocusing: focus)
        }
    }
}
