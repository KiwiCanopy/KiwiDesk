import AppKit
import KiwiDeskCore
import SwiftUI

/// What the footer reads of ⌘Q, ⌘H and ⌘W (#3951).
struct JumpFooterActs: Equatable {
    /// The ones that would act on the selection, which light.
    var live: Set<JumpAct> = []
    /// Whether ⌘H shows a hidden app again.
    var shows = false
}

/// The line while ⌘ alone is held (#3951, owner 2026-12-17): the ⌘
/// hints in words, every other key folded to its keycap. A line of
/// its own, so the one at rest keeps its widths.
extension JumpFooter {
    struct CommandHint: Equatable {
        let text: String
        var keycap = false
        var lit = false
        var act: JumpAct?
    }

    /// nil where ⌘ is not held alone or the keys act on nothing
    /// here. The opener's ⌘ still held counts, as for the keys.
    var commandLine: [CommandHint]? {
        guard let acts, now == .command, !naming else { return nil }
        let three = JumpAct.allCases.map {
            CommandHint(
                text: JumpActText.hint($0, shows: acts.shows),
                lit: acts.live.contains($0),
                act: $0
            )
        }
        let tab = CommandHint(
            text: "⇥",
            keycap: true,
            lit: tabSteps(now) || (scope == .windows && openerLit(now))
        )
        switch scope {
        case .windows: return windowsCommand + three + [tab]
        case .desktops: return desktopsCommand + three + [tab]
        case .shortcuts, .view: return nil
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
                lit: lit.contains(hint.rawValue)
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

    /// The line with its last `shed` hints gone: ⌘W, ⌘H and ⌘Q
    /// first, then the rest from the end.
    static func shedding(
        _ line: [CommandHint],
        _ shed: Int
    ) -> [CommandHint] {
        let acts = line.indices.filter { line[$0].act != nil }
        let others = line.indices.filter { line[$0].act == nil }
        let gone = Set((others + acts).suffix(shed))
        return line.indices.filter { !gone.contains($0) }.map { line[$0] }
    }

    func commandFitted(_ line: [CommandHint]) -> some View {
        ViewThatFits(in: .horizontal) {
            ForEach(0...line.count, id: \.self) { shed in
                commandRow(Self.shedding(line, shed))
            }
        }
    }

    func commandRow(_ line: [CommandHint]) -> some View {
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
        .fixedSize(horizontal: true, vertical: false)
    }
}
