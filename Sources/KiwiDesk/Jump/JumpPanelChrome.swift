import KiwiDeskCore
import SwiftUI

/// The panel's static key hints for its scope — hidden from
/// VoiceOver, whose row actions say the same (#1875 ▸ footer).
/// Short of room, it sheds hints from the end, the Windows side
/// first collapsing its modifier hints to keycaps (#3249); a hint
/// keeps its index, so a lit one stays lit while it is shown.
struct JumpFooter: View {
    let scope: JumpScope
    /// The sides ⇥ steps through; one alone has no side hint (#4166).
    var sides = KiwiHubSides().shown
    /// The modifiers a pick reads, the opener's still-held ones
    /// left out (#3168): the pick hints light from them.
    var modifiers: NSEvent.ModifierFlags = []
    /// The keys held now, ⌃ included, which Tab, the opener and its
    /// back chord read, as the panel does (#3677); nil reads
    /// `modifiers`, nothing being latched.
    var heldNow: NSEvent.ModifierFlags?
    /// Whether a row or tile is selected; with none, nothing lights.
    var hasSelection = true
    /// Whether Swap here would trade the selected row, and whether
    /// Move here would take it; a refused one lights nothing under
    /// its modifier (#2885).
    var selectionSwaps = true
    var selectionMoves = true
    /// Whether the selection is an Applications row, whose ↩ opens
    /// the app: the first hint then reads "↩ Open" (#3704).
    var selectionOpens = false
    /// Whether More windows is open, while its line is selected: ↩
    /// then opens or closes it (#4539); nil on any other row.
    var moreOpen: Bool?
    /// Whether ⌘↩ has an app to open a window of: a selected row, or
    /// the strip on an app's tile (#3704).
    var opensNewWindow = false
    /// How many items the View side's ⌘ digits reach on the
    /// selected line (#2309 ruling 7).
    var quickCount = 9
    /// Whether ↩ turns KiwiVision off, which the lit hint then
    /// says instead of Apply (#2103 ruling 56).
    var turnsOff = false
    /// Whether the field names a profile: ↩ saves, Esc goes back,
    /// and no digit picks (#2359).
    var naming = false
    /// The Spaces side's layer, which picks its hints (#1229).
    var desktops: DesktopsFooterState?
    /// The Clipboard side's state, which words its hints (#4167).
    var clipboard: ClipboardFooterState?
    /// Whether the Windows strip has more than one app to step
    /// through (#3159).
    var stripSteps = false
    /// The last-app opener as bound; nil where it is unbound, which
    /// leaves its hint out (#3159). Its ⇧ form steps the strip back
    /// (#3135).
    var lastAppCombo: KeyCombo?
    /// The keys the current layer takes from a hint (#4267), and
    /// whether Hyper is held, so its chords are the bare keys.
    var layer = JumpLayerKeys()
    /// The key code that types a letter on the active layout.
    var letterKey: (String) -> UInt32? = LayoutKeyGlyph.keyCode(typing:)
    /// The keys whose letting go picks, which the first hint then
    /// names in ↩'s place (#3964).
    var release: JumpRelease?
    /// Whether the Spaces side draws ⌃↩'s hint as its keycap
    /// where the line runs short (#3769).
    var followFolded = false
    /// What ⌘Q, ⌘H, ⌘W and ⌘M would do, where they act (#3951).
    var acts: JumpFooterActs?
    /// What is still there after one of them, in place of the hints.
    var notice: String?

    @Environment(\.kiwiDeskReduceMotion) var reduceMotion

    var body: some View {
        if let refusal = desktops?.refusal {
            desktopsRefusal(refusal)
        } else if let notice {
            Text(notice)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .accessibilityHidden(true)
        } else if let line = commandLine {
            commandFitted(line)
                .font(.caption)
                .lineLimit(1)
        } else if let line = moveLineupLine {
            moveLineupFitted(line)
                .font(.caption)
                .lineLimit(1)
        } else if scope == .windows {
            windowsFitted
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        } else {
            fitted
        }
    }

    private var fitted: some View {
        ViewThatFits(in: .horizontal) {
            // A side's leading hints never shed (#1229 ▸ Footer).
            ForEach(fitSteps, id: \.self) { step in
                folding(step.folded).stable(step.shown)
            }
            // Past every candidate the line truncates rather than
            // spill onto the side's controls.
            row([], fixed: false)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    /// The first `shown` hints as wide as under any held state, so
    /// a press re-words the line and never sheds the hint it lights
    /// (#3667, as #3249 fits the Windows line).
    private func stable(_ shown: Int) -> some View {
        ZStack {
            ForEach(fittingLines(shown), id: \.self) {
                row($0).hidden()
            }
            row(Array(hints.prefix(shown)))
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    /// One candidate line of `shown`; a line that is not `fixed`
    /// truncates to the room it is given.
    func row(_ shown: [String], fixed: Bool = true) -> some View {
        let entries = scope == .spaces ? desktopsEntries : []
        let keycaps = Set(entries.indices.filter { entries[$0].keycap })
        return HStack(spacing: 8) {
            ForEach(Array(shown.enumerated()), id: \.offset) { index, hint in
                let ink =
                    lit.contains(index)
                    ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)
                if index > 0 { Text(verbatim: "·") }
                if keycaps.contains(index) {
                    JumpKeycap(glyph: hint).foregroundStyle(ink)
                } else {
                    Text(hint).foregroundStyle(ink)
                }
            }
            .accessibilityHidden(true)
        }
        .fixedSize(horizontal: fixed, vertical: false)
    }

    /// How many leading hints never shed: the Spaces side's ↩
    /// chords, or its three carry keys (#1229), and Clipboard's ↩ and
    /// ⇧↩; every other side sheds them all.
    var keeps: Int {
        switch scope {
        case .spaces:
            let three = desktops?.isCarrying == true || showsFollow
            let floor = three ? 3 : 2
            return min(floor, hints.count)
        case .clipboard: return clipboardKeeps
        case .windows, .shortcuts, .view:
            return 0
        }
    }
}

extension JumpFooter {
    /// The hints in full ink, as indices into `hints` (#2246, as
    /// amended by #3667): every press that acts now, read off
    /// `JumpKey` — the pick and the chords the held keys complete,
    /// which need a selection, and the side switch, last, wherever
    /// Tab steps a side. Bare navigation never lights.
    var lit: Set<Int> {
        var lit: Set<Int> = []
        if hasSelection {
            switch scope {
            case .spaces: lit = desktopsLit
            case .windows: lit = Set([windowsLeading].compactMap { $0 })
            case .view: lit = Set([viewPick].compactMap { $0 })
            case .clipboard: lit = clipboardLit
            case .shortcuts: break
            }
            if let digits = openerDigits { lit.insert(digits) }
        }
        if scope == .windows {
            lit.formUnion(windowsOpenerLit)
            lit.formUnion(windowsNewWindowLit)
        }
        let count = hints.count
        if count > 0, tabLit { lit.insert(count - 1) }
        return lit
    }

    /// What Tab does under `held`, ⌃ counted: step a side, forward
    /// or back, or nothing (nil), as the panel itself reads it.
    func tabStep(_ held: NSEvent.ModifierFlags) -> Bool? {
        if sides.count < 2 || tabIsOpener(held) { return nil }
        let key = JumpKey.of(
            keyCode: JumpKey.tab,
            modifiers: held,
            scope: scope,
            naming: naming
        )
        if case .stepScope(let forward) = key { return forward }
        return nil
    }

    /// Whether Tab under `held` steps a side.
    func tabSteps(_ held: NSEvent.ModifierFlags) -> Bool {
        tabStep(held) != nil
    }

    /// The View side's pick: ↩ Apply, else its ⌘ digits.
    private var viewPick: Int? {
        let held = modifiers
        let one = UInt16(JumpKey.digitRows[0])
        if case .quick(_, let moveHere) = JumpKey.of(
            keyCode: one,
            modifiers: held,
            scope: scope,
            naming: naming
        ) {
            return moveHere || isTaken(Self.digitKeys(quickCount)) ? nil : 1
        }
        // View: ↩ Apply.
        switch JumpKey.of(
            keyCode: JumpKey.returnKey,
            modifiers: held,
            scope: scope,
            naming: naming
        ) {
        case .pick(let moveHere):
            return moveHere || isTaken(JumpKey.returnKey) ? nil : 0
        default: return nil
        }
    }

    /// The side switch worded for `held`: ⇥ and the next side, or
    /// ⇧⇥ and the previous one where ⇧ makes Tab step back; nil
    /// with one side on.
    func sideHint(_ held: NSEvent.ModifierFlags) -> String? {
        guard sides.count > 1 else { return nil }
        let back = tabStep(held) == false
        return L(
            "jump.footer.scope",
            "%1$@ %2$@",
            back ? "⇧⇥" : "⇥",
            scope.stepped(forward: !back, in: sides).title
        )
    }

    var hints: [String] {
        let other = [sideHint(now)].compactMap { $0 }
        switch scope {
        case .spaces:
            return desktopsHints
        case .clipboard:
            return clipboardEntries.map(\.text)
        case .windows:
            return windowsSlots(held: modifiers).map(\.text)
        case .shortcuts:
            // Edit in Settings… stands beside the hints with its
            // own chord.
            return other
        case .view where naming:
            return [
                L("view_picker.footer.save", "%1$@ Save", "↩"),
                L("view_picker.footer.back", "%1$@ Back", "Esc"),
            ] + other
        case .view:
            let digits = quickCount > 1 ? "⌘1–\(quickCount)" : "⌘1"
            let apply =
                turnsOff
                ? ViewPickText.turnOffFooter
                : L("layout_picker.footer.apply", "%1$@ Apply", "↩")
            let quick = L(
                "layout_picker.footer.quick",
                "%1$@ Quick apply",
                digits
            )
            // Nothing matched: no digit reaches anything.
            let picks = quickCount > 0 ? [apply, quick] : [apply]
            return picks + [ViewPickText.lineHint("↑↓")] + other
        }
    }
}

/// The scope switch at the field's trailing end (#2229): a click
/// target and a mark of where ⇥ goes. The panel reads Tab ahead of
/// every view, so the field keeps the keys. Symbols only, in every
/// language: the title is the tooltip and VoiceOver name, and every
/// side's live chord stands in for its symbol while ⌘ is held
/// (#4168, amending #1229).
struct JumpScopeSwitch: View {
    @ObservedObject var model: JumpModel

    var body: some View {
        let sides = model.sides
        return SegmentedPicker(
            spokenLabel: JumpScope.switchName,
            reservesWeight: true,
            hints: model.chords,
            showsHints: model.input.commandHeld,
            spokenHint: LayoutPickText.chordHint,
            symbols: Dictionary(
                uniqueKeysWithValues: sides.map {
                    ($0, ShortcutsReferenceBuilder.sideSymbol($0))
                }
            ),
            selection: Binding(
                get: { model.scope },
                set: { model.setScope($0) }
            ),
            options: sides.map { ($0.title, $0) }
        )
        .controlSize(.small)
        .fixedSize()
    }
}
