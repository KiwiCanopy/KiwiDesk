import SwiftUI

/// The motion between the two roots (#4152 ▸ Ruling 7): the old
/// root lifts away, the new one drops in item by item, the sidebar
/// slides. A page to a page swaps at once. Plain values: every
/// reader gates its own animation under Reduce Motion.
enum ShellMotion {
    /// The sidebar's entry, the save pill's shift with it, and an
    /// arriving item's travel.
    private static let spring = Animation.spring(
        response: 0.7,
        dampingFraction: 0.86
    )
    /// How far a root lifts as it leaves and drops as it arrives.
    static let lift: CGFloat = 14
    /// An arriving item's fade.
    static let fade = Animation.easeOut(duration: 0.2)
    /// Its travel, which settles after the text can be read (owner,
    /// 2026-12-24).
    static let drop = spring
    /// How long before the old root is gone the new one starts, so
    /// no frame is blank.
    static let overlap: Double = 0.06
    /// Each item's lag behind the one above it, flat from
    /// `lastStep` on.
    static let stagger: Double = 0.03
    static let lastStep = 5

    /// The sidebar's motion, and the save pill's beside it. A return
    /// mid-way takes no wait.
    static func sidebar(leaves: Bool, waits: Bool = true) -> Animation {
        if leaves { return .easeIn(duration: Branch.advanced.leave) }
        return waits ? spring.delay(Branch.advanced.wait) : spring
    }

    static func stepDelay(_ index: Int) -> Double {
        Double(min(index, lastStep)) * stagger
    }

    /// Which root the shell shows, the one value its motion keys on.
    enum Branch: Equatable {
        case simple, advanced

        /// How long this root takes to leave; the sidebar leaves
        /// with Advanced.
        var leave: Double { self == .simple ? 0.16 : 0.25 }

        /// How long this root waits for the other to leave.
        var wait: Double {
            (self == .simple ? Branch.advanced : .simple).leave
                - ShellMotion.overlap
        }
    }
}

/// How the root shown last arrived (#4152 ▸ Ruling 7), written with
/// the root by `SettingsModel.show(_:arrival:)`.
enum RootArrival: Equatable {
    /// At once: a fresh open.
    case still
    /// Its page fades in whole, so nothing competes with the
    /// highlight a link lands on.
    case fades
    /// Item by item, from above: the switch and the bare Advanced
    /// link.
    case drops
}

private struct RootArrivalKey: EnvironmentKey {
    static let defaultValue = RootArrival.still
}

private struct RootDroppingKey: EnvironmentKey {
    static let defaultValue = false
}

private struct RootWaitKey: EnvironmentKey {
    static let defaultValue: Double = 0
}

extension EnvironmentValues {
    /// The shell's arrival, read by a leaving root too: its own
    /// transition keeps the values of its last render.
    var rootArrival: RootArrival {
        get { self[RootArrivalKey.self] }
        set { self[RootArrivalKey.self] = newValue }
    }

    /// True for a dropping root's first update alone: its steps
    /// hold their items above their places until it clears.
    var rootDropping: Bool {
        get { self[RootDroppingKey.self] }
        set { self[RootDroppingKey.self] = newValue }
    }

    /// What `ShellMotion.Branch.wait` says for the root around it.
    var rootWait: Double {
        get { self[RootWaitKey.self] }
        set { self[RootWaitKey.self] = newValue }
    }
}

/// A block's distance above its place. It interpolates the distance
/// itself: a bare `.offset` in a scoped `.animation(_:body:)` hands
/// its move to its children, outside the scope, and jumps.
private struct RootLift: ViewModifier, Animatable {
    var y: CGFloat

    nonisolated var animatableData: CGFloat {
        get { y }
        set { y = newValue }
    }

    func body(content: Content) -> some View { content.offset(y: y) }
}

extension View {
    /// Stands `ShellMotion.lift` above its place while `lifted`.
    func rootLift(_ lifted: Bool) -> some View {
        modifier(RootLift(y: lifted ? -ShellMotion.lift : 0))
    }

    /// Fades the view as one picture: a bare `.opacity` reaches each
    /// layer on its own, so a card's halo or a picker's highlight
    /// shows through what covers it.
    func rootFade(_ hidden: Bool) -> some View {
        compositingGroup().opacity(hidden ? 0 : 1)
    }
}
