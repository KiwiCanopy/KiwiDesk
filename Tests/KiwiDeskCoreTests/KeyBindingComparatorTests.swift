import Foundation
import Testing

@testable import KiwiDeskCore

/// Comparator-contract parity net (AGENTS.md §5): KeyBinding's
/// field list is hand-mirrored across CodingKeys /
/// `init(from:)` / `encode` / `==` / `sameAction`. Two
/// equality notions coexist deliberately — `==` is
/// persisted-value identity (drives the gui.json dirty
/// check), `sameAction` is cascade identity (combo + lua;
/// display metadata never reads as profile divergence). These
/// tests force a conscious which-notion decision when a field
/// is added, instead of a silent default.
@Suite("KeyBinding comparator contract (#55)")
struct KeyBindingComparatorTests {

    private let row = KeyBinding(
        combo: "alt+h",
        lua: "focus_left",
        kind: .custom,
        label: "Focus left"
    )

    @Test("== distinguishes every persisted field")
    func fullEqualityDistinguishesEachField() {
        var combo = row
        combo.combo = "alt+j"
        #expect(combo != row)

        var lua = row
        lua.lua = "focus_right"
        #expect(lua != row)

        var kind = row
        kind.kind = .navigation
        #expect(kind != row)

        var label = row
        label.label = "Other"
        #expect(label != row)

        #expect(row == row)
    }

    @Test("sameAction distinguishes exactly combo + lua")
    func sameActionIsComboPlusLuaOnly() {
        var combo = row
        combo.combo = "alt+j"
        #expect(!combo.sameAction(as: row))

        var lua = row
        lua.lua = "focus_right"
        #expect(!lua.sameAction(as: row))

        // Display metadata must NOT read as divergence.
        var kind = row
        kind.kind = .navigation
        #expect(kind.sameAction(as: row))

        var label = row
        label.label = "Other"
        #expect(label.sameAction(as: row))

        // What a binding says of itself is display too (#2544).
        var meta = row
        meta.meta = KeyBindingMeta(desc: "D", group: "G", symbol: "star")
        #expect(meta.sameAction(as: row))
        #expect(meta != row)
    }

    /// A sequence compares whole, but how a step is filed is display
    /// there too (#4294).
    @Test("sameAction ignores how a sequence's step is filed, no more")
    func sameActionOnSteps() {
        func sequence(_ edit: (inout KeyBinding) -> Void) -> KeyBinding {
            var step = row
            edit(&step)
            return KeyBinding(
                combo: "alt+b",
                kind: .sequence,
                label: "Lead",
                steps: [
                    KeyBinding(combo: "x", kind: .sequence, steps: [step])
                ]
            )
        }
        let stored = sequence { _ in }
        let filed = sequence {
            $0.kind = .navigation
            $0.label = "Focus"
        }
        #expect(filed != stored)
        #expect(filed.sameAction(as: stored))

        let edits: [(inout KeyBinding) -> Void] = [
            { $0.combo = "v" }, { $0.lua = "focus_right" },
            { $0.label = "Mine" }, { $0.desc = "Mine" },
        ]
        for edit in edits {
            #expect(!sequence(edit).sameAction(as: stored))
        }
        var renamed = stored
        renamed.label = "Other"
        #expect(!renamed.sameAction(as: stored))
        var longer = stored
        longer.steps?.append(row)
        #expect(!longer.sameAction(as: stored))
        #expect(!row.sameAction(as: stored))
    }

    /// Forget-proof net: a NEW stored property fails this
    /// count first — add it to CodingKeys, `init(from:)`,
    /// `encode`, `==`, and DECIDE whether `sameAction` sees
    /// it, then update the count here last.
    @Test("Stored-property count pins the mirrored field list")
    func storedPropertyCount() {
        let children = Mirror(reflecting: row).children
        // id + combo + lua + kind + label + desc + group + symbol
        // + steps, which `sameAction` compares in order (#1871)
        #expect(children.count == 9)
    }
}
