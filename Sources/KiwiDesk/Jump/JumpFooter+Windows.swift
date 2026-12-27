import AppKit
import KiwiDeskCore
import SwiftUI

/// The Windows footer's own hints, in their order; the lit index
/// and the collapse both count by it (#3249).
enum WindowsHint: Int, CaseIterable {
    case jump, moveHere, swapHere, digits, newWindow
}

/// One Windows footer hint: its words, and the keycap it collapses
/// to where the line runs short (#3249); nil for a hint that only
/// sheds.
struct JumpFooterSlot: Equatable {
    let text: String
    let keycap: String?
    /// Whether it is the hint the held modifiers pick, which keeps
    /// it worded.
    let held: Bool
    var role = Role.own

    /// What a slot is, which decides how early it sheds where the
    /// line runs short (#3159, #3667).
    enum Role {
        case own, apps, opener, side, newWindow

        /// The highest sheds first, then the rest from the end; ⌘↩
        /// before Next app, its row's VoiceOver action naming it too
        /// (#3704).
        var sheds: Int {
            switch self {
            case .own: 0
            case .apps: 1
            case .side: 2
            case .opener: 3
            case .newWindow: 4
            }
        }
    }
}

extension JumpFooter {
    /// The hints that collapse, in order, a level at a time (#3249
    /// ▸ Ruling 3); ↩ Jump never does. ⌘↩ collapses with the ⌘
    /// digits into their one ⌘ keycap (#3704, fixed by #3769).
    static let collapseOrder: [[WindowsHint]] = [
        [.swapHere], [.digits, .newWindow], [.moveHere],
    ]

    /// Every chord of the three modifiers. A collapse level is chosen
    /// only where every state over them fits (`fittingStates`), so a
    /// press never changes which hints are keycaps.
    static let heldStates: [NSEvent.ModifierFlags] = [
        [], .shift, .option, .command, [.shift, .option],
        [.shift, .command], [.option, .command],
        [.shift, .option, .command],
    ]

    /// The hint `held` picks, read off `JumpKey` as the lit hint is:
    /// the digits where they answer the chord, the opener's ⌘ beside
    /// a fresh ⇧ or ⌥ counted (#4353), else ↩'s pick.
    func windowsPick(_ held: NSEvent.ModifierFlags) -> WindowsHint? {
        if digitsThroughOpener, !held.isDisjoint(with: [.shift, .option]) {
            return .digits
        }
        switch JumpKey.of(
            keyCode: UInt16(JumpKey.digitRows[0]),
            modifiers: held,
            scope: .windows,
            naming: naming
        ) {
        // A held chord the digits answer lights them first, though
        // ↩ under it picks as well (#2931 ▸ Ruling 5).
        case .quick, .quickSwap: return .digits
        default: break
        }
        switch JumpKey.of(
            keyCode: JumpKey.returnKey,
            modifiers: held,
            scope: .windows,
            naming: naming
        ) {
        case .pick(let moveHere): return moveHere ? .moveHere : .jump
        case .swapHere: return .swapHere
        default: return nil
        }
    }

    /// Whether `held` with ↩ presses ⌘↩, read off `JumpKey`.
    func newWindowPressed(_ held: NSEvent.ModifierFlags) -> Bool {
        JumpKey.of(
            keyCode: JumpKey.returnKey,
            modifiers: held,
            scope: .windows,
            naming: naming
        ) == .newWindow
    }

    /// The lit ⌘↩: where ⌘ presses it and the selection, or the
    /// strip's tile, names an app (#3704).
    var windowsNewWindowLit: Set<Int> {
        guard opensNewWindow, newWindowPressed(modifiers),
            !isTaken(JumpKey.returnKey)
        else { return [] }
        let slots = windowsSlots(held: modifiers)
        return Set(slots.indices.filter { slots[$0].role == .newWindow })
    }

    /// The lit Windows opener: its entry where the held keys press
    /// its chord, with or without a selection (#3667).
    var windowsOpenerLit: Set<Int> {
        guard openerActs else { return [] }
        let slots = windowsSlots(held: modifiers)
        return Set(slots.indices.filter { slots[$0].role == .opener })
    }

    /// The Windows pick: ↩'s or the digits', unless the selection
    /// would refuse it (#2885) or a shortcut takes its key (#4267).
    var windowsLeading: Int? {
        let pick = windowsPick(modifiers)
        // Letting go picks without a key (#3964).
        let letsGo = pick == .jump && release != nil
        let keys = pick == .digits ? Self.digitKeys() : [JumpKey.returnKey]
        guard letsGo || !isTaken(keys) else { return nil }
        switch pick {
        case .moveHere:
            return selectionMoves ? WindowsHint.moveHere.rawValue : nil
        case .swapHere:
            return selectionSwaps ? WindowsHint.swapHere.rawValue : nil
        default: return pick?.rawValue
        }
    }

    /// Jump, Move here, Swap here, the digits, worded for `held`,
    /// then the navigation hints, worded for the keys held now
    /// (#3677), the side switch last (#3667).
    func windowsSlots(held: NSEvent.ModifierFlags) -> [JumpFooterSlot] {
        let worded = windowsPick(held)
        let own: [(WindowsHint, String, String?)] = [
            (
                .jump,
                pickHint,
                nil
            ),
            (
                .moveHere,
                L("jump.footer.move_here", "%1$@ Move here", "⇧↩"),
                "⇧"
            ),
            (
                .swapHere,
                L("jump.footer.swap_here", "%1$@ Swap here", "⌥↩"),
                "⌥"
            ),
            (.digits, Self.digitsHint(held), "⌘"),
        ]
        return own.map { hint, text, keycap in
            JumpFooterSlot(
                text: text,
                keycap: keycap,
                held: keycap != nil
                    && (hint == worded
                        || (hint == .digits && digitsThroughOpener))
            )
        }
            // At `WindowsHint.newWindow`'s place, which the collapse
            // counts by; ⌘ alone presses ⌘↩ as well as the digits
            // (#3667).
            + [
                JumpFooterSlot(
                    text: JumpAppText.footerNewWindow,
                    keycap: "⌘",
                    held: newWindowPressed(held),
                    role: .newWindow
                )
            ] + windowsNavigation(now)
    }

    /// The Windows digits' hint: ⇧ and ⌥ already rewrite it to
    /// what the digits then do; ⌘ joining only lights it.
    static func digitsHint(_ held: NSEvent.ModifierFlags) -> String {
        if held.contains(.option) {
            return L(
                "jump.footer.quick_swap_here",
                "%1$@ Quick swap here",
                "⌥⌘1–9"
            )
        }
        if held.contains(.shift) {
            return L(
                "jump.footer.quick_move_here",
                "%1$@ Quick move here",
                "⇧⌘1–9"
            )
        }
        return L("jump.footer.quick", "%1$@ Quick jump", "⌘1–9")
    }

    /// The fewest keycaps at which every held state fits, then, past
    /// all of them, the line shedding from the end (#3249).
    /// The candidates are one list of `WindowsFit` steps, so their
    /// ids never collide: `ViewThatFits` traps on a repeated child id
    /// (#3271).
    var windowsFitted: some View {
        let levels = Self.collapseOrder.count
        let count = windowsSlots(held: modifiers).count
        return ViewThatFits(in: .horizontal) {
            ForEach(
                WindowsFit.steps(levels: levels, count: count),
                id: \.self
            ) { step in
                switch step {
                case .collapsed(let level):
                    windowsStable(level)
                case .shed(let shown):
                    windowsRow(
                        held: modifiers,
                        level: levels,
                        shown: shown,
                        lit: lit
                    )
                }
            }
            row([], fixed: false)
        }
    }

    /// The line at `level` as wide as its widest held state, so the
    /// fit is decided once per locale and a press only re-words it.
    private func windowsStable(_ level: Int) -> some View {
        ZStack {
            ForEach(fittingWindows(level), id: \.self) { state in
                holding(state).windowsRow(
                    held: NSEvent.ModifierFlags(rawValue: state.latched),
                    level: level
                ).hidden()
            }
            windowsRow(held: modifiers, level: level, lit: lit)
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    /// One Windows line: `level` slots of `collapseOrder` drawn as
    /// keycaps, save the one `held` words, `shown` slots at most. A
    /// changed hint eases its width as a row's ⌘ digit does (#1875);
    /// the lit hint is the only one in full ink.
    func windowsRow(
        held: NSEvent.ModifierFlags,
        level: Int,
        shown: Int? = nil,
        lit: Set<Int> = []
    ) -> some View {
        let all = windowsSlots(held: held)
        let drawn = windowsDrawnSlots(held: held, level: level, shown: shown)
        return HStack(spacing: 8) {
            ForEach(Array(drawn.enumerated()), id: \.offset) { place, slot in
                let ink =
                    lit.contains(slot.index)
                    ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
                if place > 0 { Text(verbatim: "·") }
                // A keycap takes an unlit hint's ink, never brighter
                // (#3769).
                if slot.text == all[slot.index].keycap {
                    JumpKeycap(glyph: slot.text)
                        .foregroundStyle(ink)
                        .transition(.opacity)
                } else {
                    Text(slot.text)
                        .foregroundStyle(ink)
                        .transition(.opacity)
                }
            }
            .accessibilityHidden(true)
        }
        .animation(
            reduceMotion ? nil : .easeOut(duration: 0.15),
            value: drawn.map(\.text)
        )
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// One `windowsFitted` candidate: the line at a keycap collapse
/// level, or past all of them shedding to `shown` hints.
fileprivate enum WindowsFit: Hashable {
    case collapsed(Int)
    case shed(Int)

    /// Every collapse level, then the line shedding from the end.
    static func steps(levels: Int, count: Int) -> [WindowsFit] {
        (0...levels).map(collapsed) + (0...count).reversed().map(shed)
    }
}
