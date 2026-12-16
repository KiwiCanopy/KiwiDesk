import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The row's reading of a conflict (#1126): the same Core
/// `Conflict` reads DEAD or DORMANT by the machine's live
/// enabled state (#1105), and only a live macOS chord is dead.
/// Pure — no model, no locale, no scan. Conflicts come through
/// the one public door, `KeybindingConflicts.conflict`, which is
/// also the door `ConflictText.severity` takes.
struct ConflictSeverityTests {
    private func row(
        _ combo: String,
        _ label: String,
        lua: String = "KiwiDesk.focus(\"left\")"
    ) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: lua,
            kind: .navigation,
            label: label
        )
    }

    /// ⌃↑ is Mission Control, a symbolic hotkey that ships ON; ⌘W
    /// is Close Window, a register chord with no symbolic id;
    /// ⌃⌥⌘8 is Invert Colors, one of the chords that ships OFF.
    private func conflict(
        _ combo: String,
        in others: [KeyBinding] = []
    ) -> Conflict? {
        let binding = row(combo, "Focus window left")
        return KeybindingConflicts.conflict(
            for: binding,
            in: [binding] + others,
            distinguishingSides: false
        )
    }

    /// Measured 2026-09-03 (#1126): macOS answers an enabled
    /// symbolic hotkey before the binding hears the press.
    @Test("a live symbolic hotkey reads dead")
    func liveSymbolicHotkeyIsDead() throws {
        let found = try #require(conflict("control+up"))
        let severity = ConflictSeverity.of(
            found,
            disabled: [],
            tapRefused: false
        )
        #expect(severity == .dead(.missionControl))
        #expect(severity.isDead)
    }

    /// ⌘W is every app's Close, and KiwiDesk wins it (measured
    /// 2026-09-03): the row works, the apps lose the item.
    @Test("an app accelerator shadows apps, never dead")
    func appAcceleratorShadowsApps() throws {
        let closeWindow = try #require(conflict("command+w"))
        let severity = ConflictSeverity.of(
            closeWindow,
            disabled: [],
            tapRefused: false
        )
        #expect(severity == .shadowsApps(.closeWindow))
        #expect(!severity.isDead)
    }

    /// ⌥⌘Esc is system-level and outside the symbolic table; the
    /// press test found macOS answers it ahead of a Carbon row
    /// (#1275). ⌘Tab, its twin there, rides the tap (#3136).
    @Test("a system-level chord outside the table is dead")
    func systemLevelChordIsDead() throws {
        let found = try #require(conflict("command+option+escape"))
        let severity = ConflictSeverity.of(
            found,
            disabled: [],
            tapRefused: false
        )
        #expect(severity == .dead(.forceQuit))
        #expect(severity.isDead)
    }

    /// Measured 2026-11-14 (#3239), macOS 27.2: a posted ⌃⌥Space
    /// switched the input source with nothing bound, and a leader's
    /// tap swallowed it every time with no switch. Measured by hand
    /// with a source poller 2026-11-19 (#3504): a Carbon row on
    /// ⌃⌥Space fired nine times with no switch, while one on ⌃Space
    /// fired AND switched. So any row takes ⌃⌥Space, and a Carbon
    /// row on ⌃Space is the one that fires beside macOS.
    @Test("any row takes ⌃⌥Space; a Carbon ⌃Space row shares")
    func rowsTakeTheInputSourceChord() throws {
        let leader = KeyBinding(combo: "ctrl+alt+space", kind: .sequence)
        let onLeader = try #require(
            KeybindingConflicts.conflict(
                for: leader,
                in: [leader],
                distinguishingSides: false
            )
        )
        let carbon = try #require(conflict("ctrl+alt+space"))
        for found in [onLeader, carbon] {
            for disabled: Set<SystemShortcut> in [[], [.inputSourceNext]] {
                let severity = ConflictSeverity.of(
                    found,
                    disabled: disabled,
                    tapRefused: false
                )
                #expect(severity == .winsFromMacOS(.inputSourceNext))
                #expect(!severity.isDead)
            }
        }
        #expect(
            SystemShortcut.allCases.filter {
                $0.answer(on: .carbon) == .kiwiDesk
            } == [.inputSourceNext]
        )
        #expect(
            SystemShortcut.allCases.filter {
                $0.answer(on: .carbon) == .both
            } == [.inputSourcePrevious]
        )
    }

    /// The population the static set was wrong for, both ways
    /// (#1105): the SAME conflict is dormant on a machine that
    /// has Invert Colors off and dead on one that has it on.
    @Test("a switched-off macOS chord reads dormant, not dead")
    func disabledSystemChordIsDormant() throws {
        let invert = try #require(
            conflict("control+option+command+8")
        )
        let off = ConflictSeverity.of(
            invert,
            disabled: [.invertColors],
            tapRefused: false
        )
        #expect(off == .dormant(.invertColors))
        #expect(!off.isDead)
        let on = ConflictSeverity.of(invert, disabled: [], tapRefused: false)
        #expect(on == .dead(.invertColors))
    }

    /// The disabled set is read per SHORTCUT: another family
    /// being off says nothing about this chord.
    @Test("another chord's disablement does not soften this one")
    func disablementIsPerShortcut() throws {
        let found = try #require(conflict("control+up"))
        let severity = ConflictSeverity.of(
            found,
            disabled: [.invertColors, .zoomToggle],
            tapRefused: false
        )
        #expect(severity == .dead(.missionControl))
    }

    /// The door all three row surfaces take must THREAD the
    /// live set, not merely accept it: dropping the argument on
    /// the floor inside `severity` left every other clause here
    /// green (guard-prover, 2026-09-03), which is the whole
    /// #1105 dormant/dead split going unwatched.
    @Test("the severity door honours the disabled set it is given")
    func doorThreadsTheDisabledSet() {
        let row = row("control+option+command+8", "Move to Space 8")
        #expect(
            ConflictText.severity(
                for: row,
                in: [row],
                disabled: [.invertColors],
                sides: false,
                tapRefused: false
            ) == .dormant(.invertColors)
        )
        #expect(
            ConflictText.severity(
                for: row,
                in: [row],
                disabled: [],
                sides: false,
                tapRefused: false
            ) == .dead(.invertColors)
        )
    }

    /// The two chord facts encode one partition, and `of` asks
    /// the accelerator class first: an accelerator that gained a
    /// live symbolic id would read `.shadowsApps`, as if it worked,
    /// with every suite still green. Derived over `allCases`, so
    /// a new case joins it for free.
    @Test("the accelerator and symbolic classes do not overlap")
    func classesArePartitioned() {
        #expect(
            SystemShortcut.allCases
                .filter(\.isUniversalAccelerator)
                .allSatisfy { $0.symbolicHotkey == nil }
        )
        // …and the filter is not vacuous.
        #expect(
            SystemShortcut.allCases.contains(where: {
                $0.isUniversalAccelerator
            })
        )
        // A Carbon row wins only a symbolic hotkey, which a plist
        // bit names, and no path wins an app's menu chord, which
        // `of` reads as the apps' first.
        #expect(
            SystemShortcut.allCases
                .filter { $0.answer(on: .carbon) != .macOS }
                .allSatisfy { $0.symbolicHotkey != nil }
        )
        #expect(
            SystemShortcut.allCases
                .filter(\.isUniversalAccelerator)
                .allSatisfy {
                    $0.answer(on: .carbon) == .macOS
                        && $0.answer(on: .keyboardTap) == .macOS
                }
        )
    }

    /// One of two duplicate rows fires (the layer is one
    /// `[KeyCombo: ref]` table), so a duplicate is never DEAD
    /// — the loud treatment is reserved for a row that cannot
    /// fire at all.
    @Test("a duplicate and an unrecognized chord are not dead")
    func duplicateAndUnrecognizedAreNotDead() throws {
        let twin = row(
            "alt+h",
            "Focus window right",
            lua: "KiwiDesk.focus(\"right\")"
        )
        let duplicate = ConflictSeverity.of(
            try #require(conflict("alt+h", in: [twin])),
            disabled: [],
            tapRefused: false
        )
        #expect(duplicate == .duplicate(twin))
        #expect(!duplicate.isDead)
        let unrecognized = ConflictSeverity.of(
            try #require(conflict("not+a+key")),
            disabled: [],
            tapRefused: false
        )
        #expect(unrecognized == .unrecognized)
        #expect(!unrecognized.isDead)
    }

    /// The tooltip's reading is the severity's, through the one
    /// `ConflictText.severity` door: a row with no conflict has
    /// no severity, and a duplicate within the layer is found
    /// against the rows it is handed.
    @Test("ConflictText derives the severity from the row's list")
    func textDerivesFromTheRow() {
        let left = row("alt+h", "Focus window left")
        let right = row(
            "alt+h",
            "Focus window right",
            lua: "KiwiDesk.focus(\"right\")"
        )
        let clean = row(
            "alt+j",
            "Focus window down",
            lua: "KiwiDesk.focus(\"down\")"
        )
        #expect(
            ConflictText.severity(
                for: left,
                in: [left, right],
                disabled: [],
                sides: false,
                tapRefused: false
            ) == .duplicate(right)
        )
        #expect(
            ConflictText.severity(
                for: clean,
                in: [left, right, clean],
                disabled: [],
                sides: false,
                tapRefused: false
            ) == nil
        )
        let controlUp = row("control+up", "Focus window left")
        #expect(
            ConflictText.severity(
                for: controlUp,
                in: [controlUp],
                disabled: [],
                sides: false,
                tapRefused: false
            ) == .dead(.missionControl)
        )
    }
}
