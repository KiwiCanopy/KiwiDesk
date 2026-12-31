import AppKit
import CoreGraphics

@testable import KiwiDeskCore

/// Five windows in one Scrolling row, swiped at the gesture's own
/// door (#4515). It needs a display to pace the row.
@MainActor
struct RowPanDesk {
    let core: KiwiCore
    let space: SpaceID
    let session = ScrollPanSession()

    func send(
        _ kind: ScrollGestureEvent.Kind,
        _ dx: Double = 0,
        at time: Double = 0,
        input: ScrollGestureEvent.Input = .trackpad,
        momentum: Bool = false
    ) {
        core.handleScrollPan(
            ScrollGestureEvent(
                chord: [.control, .option],
                kind: kind,
                input: input,
                delta: CGVector(dx: dx, dy: 0),
                momentum: momentum,
                location: .zero,
                time: time
            ),
            session: session,
            directional: true
        )
    }

    /// Slow travel of `run` points, ending in a rest.
    func drag(_ run: Double) {
        send(.began)
        send(.changed, run, at: 0)
    }

    var focused: WindowID? {
        core.state.workspaces[space]?.focused
    }
    var offset: CGFloat? {
        core.tiler.rowPan?.row.offset
    }
    var pitch: Double {
        let input = core.tiler.layoutInput(state: core.state)!
        return Double(ScrollPan(input.tiled, in: input.context)!.pitch)
    }
}

@MainActor
func rowPanDesk(
    focus: UInt32 = 3,
    share: String = "50%",
    wrap: String = "off"
) -> RowPanDesk {
    let core = makeTestCore()
    for id in 1...5 as ClosedRange<UInt32> {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(id),
                    pid: pid_t(id),
                    appName: "App\(id)"
                )
            )
        )
    }
    let space = core.state.workspaces.space(of: WindowID(1))!
    core.execute("set_focus_wrap", args: [.string(wrap)])
    core.execute("scroll.set_slot_size", args: [.string(share)])
    core.execute("scroll.set_anchor", args: [.string("center")])
    core.execute(
        "set_mode",
        args: [.string(space.raw), .string("scrolling")]
    )
    core.state.workspaces.focus(WindowID(focus), in: space)
    core.retile(animated: false)
    let desk = RowPanDesk(core: core, space: space)
    desk.session.spaceAt = { _, _ in space }
    return desk
}

extension RowPanDesk {
    /// Puts a screen on each side of the row's, or before it alone.
    @MainActor
    func wall(trailing: Bool = true) {
        let own = core.tiler.layoutInput(state: core.state)!
            .context.parkBounds!
        core.tiler.allScreenBounds = {
            [own, own.offsetBy(dx: -own.width, dy: 0)]
                + (trailing ? [own.offsetBy(dx: own.width, dy: 0)] : [])
        }
        core.retile(animated: false)
    }
}
