import AppKit

/// One ⌃⌥ + scroll gesture in progress (#1656): the Space it acts
/// on, fixed when it begins, and its meters. Held by the handler
/// `wireScrollPan` installs, never by the core.
@MainActor
final class ScrollPanSession {
    /// The Space shown under a point (AX space) — its area's on a
    /// split screen, menu bar and Dock strip included. Nil reads it
    /// live (`KiwiCore.shownSpace(atAX:)`); a suite states its own.
    var spaceAt: (@MainActor (CGPoint, StateCoordinator) -> SpaceID?)?

    var space: SpaceID?
    /// This touch moves the row itself (#4515), and its fingers.
    var movesRow = false
    var begunRow = false
    var travel = ScrollFingerTravel()
    fileprivate var meter = ScrollStepMeter(longSwipes: false, length: 1)

    init() {}
}

/// ⌃⌥ + scroll (#1656): on the Space under the pointer, focus
/// moves window to window — one per swipe or notch by default
/// (`ScrollStepMeter`). A swipe moves a Scrolling row itself
/// (`handleRowPan`, #4515); a wheel, and a row with nowhere to go,
/// step it with the ordinary focus animation, and a Monocle stack
/// flips. On every other
/// layout a swipe — a scroll with a finger phase — steps focus
/// the way the fingers go, on the axis its first step locks, and
/// a wheel notch walks the windows in array order (#3200; Natural
/// scrolling off reverses both senses upstream). A step that
/// lands on nothing — a row end with wrap off, a lone window —
/// bumps the ring as the arrow keys do (#436), once per event.
///
/// A row goes through `navigate` but not `execute`: the gesture
/// acts on the Space under the POINTER, which the focused-command
/// preflight (#292) would refuse on every first step onto another
/// screen, since the frontmost app is still the old screen's. The
/// flip's owed focus is the one part of that preamble it keeps.
extension KiwiCore {
    /// `directional` is the focus family's: a swipe steps the way
    /// it goes off a row; the walk family keeps the list.
    func handleScrollPan(
        _ event: ScrollGestureEvent,
        session: ScrollPanSession,
        directional: Bool
    ) {
        if event.kind == .began {
            beginScrollPan(at: event.location, session: session)
        }
        if handleRowPan(event, session: session) { return }
        // The finger travel the meter counts from the begin, read
        // through the one door; nil while no reader runs (#1873).
        let reading =
            event.input == .trackpad ? mouse.trackpad.travel : nil
        let steps = session.meter.feed(event, reading: reading)
        if event.kind == .ended { session.space = nil }
        guard steps != 0, let id = session.space else { return }
        // The axis this step took, re-decided per step (#1873).
        let swipe =
            directional && event.input == .trackpad
            ? session.meter.firedHorizontal : nil
        // The step a row slides by: content follows the fingers,
        // so it runs against the delta's sign. A swipe off a row
        // turns it back in `stepScrollPan`.
        let step = steps > 0 ? -1 : 1
        for _ in 0..<abs(steps) {
            // A Space no longer active is no longer the gesture's;
            // a step that lands on nothing has said so already.
            guard id == state.workspaces.activeSpace,
                let space = state.workspaces[id],
                directional
                    ? stepScrollPan(space, by: step, swipe: swipe)
                    : walkWindows(space, by: step)
            else { return }
        }
    }

    /// Fixes the gesture's Space and makes it the active one, so
    /// the focus the gesture moves lands on the screen it is on.
    private func beginScrollPan(
        at location: CGPoint,
        session: ScrollPanSession
    ) {
        session.space = nil
        let resolved = mouse.scroll.resolved
        session.meter = ScrollStepMeter(
            longSwipes: resolved.longSwipes,
            length: resolved.stepLength
        )
        guard
            let id = session.spaceAt.map({ $0(location, state) })
                ?? shownSpace(atAX: location),
            state.workspaces[id] != nil
        else { return }
        if id != state.workspaces.activeSpace {
            applyFocusedSpaceSwitch(to: id)
        }
        session.space = id
    }

    /// One window on `space`; false where it landed on nothing.
    /// `swipe` is a swipe's locked axis (horizontal or not), nil
    /// for a wheel. A row, and a swipe on any layout, go through
    /// the arrow keys' own `navigate` — row step, wrap, float tier
    /// (#488), dead-end bump (#436), deferred raise and a lens's
    /// skip alike — without warping the pointer.
    func stepScrollPan(
        _ space: Space,
        by step: Int,
        swipe: Bool?
    ) -> Bool {
        let row = space.mode.slidesAsRow
        guard row || swipe != nil else {
            let direction = Self.direction(step, horizontal: true)
            return stepInOrder(space, toward: direction, by: step)
        }
        // A row slides with the fingers; any other layout's focus
        // moves with them, so its step runs with the delta (#3200).
        let direction =
            row
            ? Self.direction(step, horizontal: rowIsHorizontal(space))
            : Self.direction(-step, horizontal: swipe ?? true)
        return navigate(
            [.string(direction.rawValue)],
            swapping: false,
            warp: false,
            wrap: focusWrap.mode.withinScreen
        ).isSuccess
    }

    /// One window of `space`'s list, the walk family's step: along
    /// the row, and through every window where columns are shared,
    /// which a row's own step passes as one (#4619).
    func walkWindows(_ space: Space, by step: Int) -> Bool {
        guard space.mode == .scrolling,
            scrollColumns(of: space).contains(where: { $0.count > 1 })
        else { return stepScrollPan(space, by: step, swipe: nil) }
        return stepInOrder(
            space,
            toward: Self.direction(step, horizontal: rowIsHorizontal(space)),
            by: step
        )
    }

    /// The axis a step on `space` runs along: the row's own where
    /// the layout has one.
    func rowIsHorizontal(_ space: Space) -> Bool {
        switch space.mode {
        case .scrolling:
            tiler.settings.resolvedScrolling(for: space.id)
                .orientation == .horizontal
        case .monocle:
            tiler.settings.resolvedMonocle(for: space.id)
                .orientation == .horizontal
        default: true
        }
    }

    /// A wheel on any other layout: the next or previous window
    /// in the Space's own order, floats included, wrapping at the ends,
    /// past every window a lens leaves out (#2103 ruling 45). A
    /// native-fullscreen member is left out: it sits on a Desktop
    /// nobody shows, so the focus gate refuses it (#1345).
    private func stepInOrder(
        _ space: Space,
        toward direction: Direction,
        by step: Int
    ) -> Bool {
        let ring = state.effectiveMembers(of: space).filter {
            state.windows[$0]?.isFullscreen != true
        }
        guard let focused = state.focusAnchor(of: space) else {
            return false
        }
        let skip = lensKeySkip() ?? { _ in false }
        guard let index = ring.firstIndex(of: focused),
            let next = Navigation.arrayStep(
                from: index,
                step: step,
                count: ring.count,
                wrap: true,
                skip: { skip(ring[$0]) }
            )
        else {
            flashDeadEnd(focused, direction: direction)
            return false
        }
        focusWindow(ring[next], warp: false)
        return true
    }

    static func direction(_ step: Int, horizontal: Bool) -> Direction {
        horizontal
            ? (step > 0 ? .right : .left)
            : (step > 0 ? .down : .up)
    }
}
