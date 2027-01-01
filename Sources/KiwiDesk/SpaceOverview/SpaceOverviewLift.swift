import CoreGraphics
import KiwiDeskCore

/// The windows in the hand in the Space overview (#4528), and the
/// place they would go to.
struct SpaceOverviewLift: Equatable {
    struct Item: Equatable {
        var window: SpaceOverviewSpace.Window
        var from: SpaceID
        /// Where it is on its way from, global AX; its size there is
        /// its own at rest.
        var start: CGRect
        /// The pointer as it left `start`.
        var startAt: CGPoint
        var id: WindowID { window.id }
    }

    /// What Core said about the place under the pointer.
    struct Answer: Equatable {
        var landing: SpaceOverviewLanding?
        var refusal: OverviewMoveRefusal?
    }

    /// Made after the wait, for the landing it was asked for.
    struct Room: Equatable {
        let landing: SpaceOverviewLanding
        /// The windows that stand in their gaps now.
        var placed: Set<WindowID>
        /// Whether the hand shrinks to the icons: everything stands in
        /// a gap, or a swap shows its two places.
        var emptiesHand: Bool
    }

    /// In the order they are dropped in.
    var items: [Item]
    /// The one the press was on.
    var grabbed: WindowID
    /// The pointer, global AX.
    var at: CGPoint
    /// What the pointer is over on the layout at rest.
    var over: SpaceOverviewLanding?
    var answer = Answer()
    /// Seconds over the same landing.
    var rested = 0.0
    /// Seconds outside the open room.
    var away = 0.0
    var room: Room?
    /// The last swap shown, until its marks have faded.
    var swap: SpaceOverviewLanding?
    /// 0 a window at its start, 1 in the stack under the pointer.
    var gather = SpaceOverviewMotion(0, response: 0.28, slack: 0.002)
    /// The icons' share of the hand, and a swap's marks.
    var settled = SpaceOverviewFade(0)

    /// How long the pointer rests before room is made.
    static let wait = 0.25
    /// How long it may be outside before the room closes.
    static let grace = 0.1
    /// How far outside a gap still counts as in it.
    static let slack: CGFloat = 4
    static let most = CGSize(width: 160, height: 120)
    /// The pointer in the front window, from its top left.
    static let hold: CGFloat = 16
    static let step: CGFloat = 8
    /// How many windows show behind the front one.
    static let behind = 3

    var ids: [WindowID] { items.map(\.id) }

    /// Where letting go now takes them.
    var landing: SpaceOverviewLanding? { room?.landing ?? answer.landing }

    /// The Space under the pointer that takes them or refuses them.
    var target: SpaceID? {
        answer.refusal == nil ? landing?.space : over?.space
    }

    /// The windows still under the pointer, the front one first.
    var inHand: [Item] {
        let held = items.filter { room?.placed.contains($0.id) != true }
        return held.filter { $0.id == grabbed }
            + held.filter { $0.id != grabbed }
    }

    /// Where the windows in the hand are drawn.
    var hand: [WindowID: SpaceOverviewModel.StoodRect] {
        inHand.enumerated().reduce(into: [:]) {
            $0[$1.element.id] = .init(
                rect: rect($1.offset, of: $1.element),
                isFlying: true
            )
        }
    }

    /// Where each window goes on from as the room closes, `stood` in
    /// their gaps; none where nobody stood in one.
    func leaving(
        _ stood: [WindowID: SpaceOverviewModel.StoodRect]
    ) -> [WindowID: SpaceOverviewModel.StoodRect] {
        room?.placed.isEmpty == false ? hand.merging(stood) { $1 } : [:]
    }

    /// Where `inHand`'s window `index` is drawn, global AX.
    func rect(_ index: Int, of item: Item) -> CGRect {
        let size = item.start.size
        let share = min(
            Self.most.width / max(size.width, 1),
            Self.most.height / max(size.height, 1),
            1
        )
        let back = CGFloat(min(index, Self.behind)) * Self.step
        let to = CGRect(
            x: at.x - Self.hold + back,
            y: at.y - Self.hold + back,
            width: size.width * share,
            height: size.height * share
        )
        let from = item.start.offsetBy(
            dx: at.x - item.startAt.x,
            dy: at.y - item.startAt.y
        )
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
            a + (b - a) * gather.x
        }
        return CGRect(
            x: mix(from.minX, to.minX),
            y: mix(from.minY, to.minY),
            width: mix(from.width, to.width),
            height: mix(from.height, to.height)
        )
    }
}
