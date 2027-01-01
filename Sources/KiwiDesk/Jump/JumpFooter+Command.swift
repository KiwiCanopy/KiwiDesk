import AppKit
import KiwiDeskCore
import SwiftUI

/// What the footer reads of ⌘Q, ⌘H, ⌘W and ⌘M (#3951).
struct JumpFooterActs: Equatable {
    /// The ones that would act on the selection, which light.
    var live: Set<JumpAct> = []
    /// The ones that undo themselves: ⌘H shows, ⌘M restores.
    var reversed: Set<JumpAct> = []
}

/// The line while ⌘ alone is held (#3951, owner 2026-12-17): the ⌘
/// hints in words, every other key folded to its keycap. A line of
/// its own, so the one at rest keeps its widths.
extension JumpFooter {
    struct CommandHint: Equatable {
        var text: String
        var keycap = false
        var lit = false
        var act: JumpAct?
        /// Goes first where the line runs short.
        var first = false
        /// The keys alone, which the hint folds to there.
        var folded: String?
    }

    /// nil where ⌘ is not held alone or the keys act on nothing
    /// here. The opener's ⌘ still held counts, as for the keys.
    var commandLine: [CommandHint]? {
        guard let acts, now == .command, !naming else { return nil }
        let worded = JumpAct.allCases.map {
            CommandHint(
                text: JumpActText.hint(
                    $0,
                    reversed: acts.reversed.contains($0)
                ),
                lit: acts.live.contains($0) && !isTaken($0),
                act: $0,
                folded: JumpActText.keys($0)
            )
        }
        let opens = scope == .windows && openerActs
        // One side on: Tab is a key here only as the opener (#4166).
        let tab =
            sides.count > 1 || (opens && tabIsOpener(now))
            ? [
                CommandHint(
                    text: "⇥",
                    keycap: true,
                    lit: tabSteps(now) || opens
                )
            ] : []
        switch scope {
        case .windows: return windowsCommand + worded + tab
        case .spaces: return desktopsCommand + worded + tab
        case .shortcuts, .view, .clipboard: return nil
        }
    }

    private var windowsCommand: [CommandHint] {
        let worded: [WindowsHint] = [.jump, .digits, .newWindow]
        let slots = windowsSlots(held: .command)
        return WindowsHint.allCases.map { hint in
            let slot = slots[hint.rawValue]
            let folds = !worded.contains(hint)
            return CommandHint(
                text: folds ? slot.keycap ?? slot.text : slot.text,
                keycap: folds,
                lit: lit.contains(hint.rawValue),
                first: hint == .newWindow
            )
        }
    }

    /// ↩ and the ⌘ chords stay in words; ⇧↩, ⌥↩ and ⌃↩ fold.
    private var desktopsCommand: [CommandHint] {
        desktopsEntries.enumerated().compactMap { index, entry in
            guard entry.key != nil else { return nil }
            let cap = Self.keycap(entry.chord)
            let folds = cap != nil
            return CommandHint(
                text: cap ?? entry.text,
                keycap: folds,
                lit: lit.contains(index)
            )
        }
    }

    /// The keycap a chord without ⌘ folds to, nil where it stays.
    private static func keycap(_ chord: NSEvent.ModifierFlags) -> String? {
        if chord.contains(.command) { return nil }
        if chord.contains(.shift) { return "⇧" }
        if chord.contains(.option) { return "⌥" }
        if chord.contains(.control) { return "⌃" }
        return nil
    }

    /// The line and what it gives up where it runs short, step by
    /// step: ⌘↩, which a row's VoiceOver action names too; the words
    /// of ⌘M, ⌘W, ⌘H and ⌘Q; then those keys; then the rest from the
    /// end. So all four keys show in every language (#4528).
    static func commandSteps(_ line: [CommandHint]) -> [[CommandHint]] {
        var steps = [line]
        var left = line
        func drop(where isGone: (CommandHint) -> Bool) {
            while let at = left.lastIndex(where: isGone) {
                left.remove(at: at)
                steps.append(left)
            }
        }
        drop { $0.first }
        for at in left.indices.reversed() {
            guard left[at].act != nil, let keys = left[at].folded
            else { continue }
            left[at].text = keys
            left[at].keycap = true
            steps.append(left)
        }
        drop { $0.act != nil }
        drop { _ in true }
        return steps
    }

    func commandFitted(_ line: [CommandHint]) -> some View {
        let steps = Self.commandSteps(line)
        return ViewThatFits(in: .horizontal) {
            ForEach(steps.indices, id: \.self) { commandRow(steps[$0]) }
        }
    }

    func commandRow(
        _ line: [CommandHint],
        fixed: Bool = true
    ) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(line.enumerated()), id: \.offset) { place, hint in
                let ink =
                    hint.lit
                    ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
                if place > 0 {
                    Text(verbatim: "·").foregroundStyle(.secondary)
                }
                if hint.keycap {
                    JumpKeycap(glyph: hint.text).foregroundStyle(ink)
                } else {
                    Text(hint.text).foregroundStyle(ink)
                }
            }
            .accessibilityHidden(true)
        }
        .fixedSize(horizontal: fixed, vertical: false)
    }
}
