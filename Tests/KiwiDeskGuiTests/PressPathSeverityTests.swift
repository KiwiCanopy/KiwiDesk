import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// One rule for a row on a macOS shortcut, whichever door hears its
/// press (#3311): `SystemShortcut.answer(on:)`, read by a
/// row's conflict through the path Core stamps on it and by a step
/// key through `ConflictSeverity.ofStep`.
struct PressPathSeverityTests {
    private func row(_ combo: String) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: "KiwiDesk.focus(\"left\")",
            kind: .navigation,
            label: "Focus window left"
        )
    }

    private func conflict(
        _ binding: KeyBinding,
        sides: Bool = false
    ) throws -> Conflict {
        try #require(
            KeybindingConflicts.conflict(
                for: binding,
                in: [binding],
                distinguishingSides: sides
            )
        )
    }

    /// Measured 2026-11-14 (#3311), macOS 27.2: with a leader on
    /// each chord, a posted press opened the sequence and macOS did
    /// nothing, where with nothing bound it opened Spotlight, Finder
    /// search, Mission Control, App windows, the screenshot tools,
    /// switched a Space, ran ⌘Tab and toggled Dock hiding. A posted
    /// ⌥⌘Esc opened no Force Quit, so that chord stays dead.
    @Test("a leader takes every measured macOS chord, save ⌥⌘Esc")
    func leaderTakesTheChord() throws {
        for (combo, shortcut) in [
            ("command+space", SystemShortcut.spotlight),
            ("command+tab", .appSwitcher),
            ("control+up", .missionControl),
            ("option+command+d", .dockHiding),
        ] {
            let leader = KeyBinding(combo: combo, kind: .sequence)
            #expect(
                ConflictSeverity.of(
                    try conflict(leader),
                    disabled: [],
                    tapRefused: false
                )
                    == .winsFromMacOS(shortcut)
            )
            // A plain row is Carbon's, save on the chords of #3136.
            let plain = ConflictSeverity.of(
                try conflict(row(combo)),
                disabled: [],
                tapRefused: false
            )
            let taken = shortcut == .spotlight || shortcut == .appSwitcher
            #expect(plain.isDead == !taken, "\(combo)")
        }
        let forceQuit = KeyBinding(
            combo: "command+option+escape",
            kind: .sequence
        )
        #expect(
            ConflictSeverity.of(
                try conflict(forceQuit),
                disabled: [],
                tapRefused: false
            )
                == .dead(.forceQuit)
        )
    }

    /// The #3311 defect: a leader and a step key on one chord are
    /// both decided by the keyboard tap, so they read alike — each
    /// macOS shortcut an open sequence passes, both rows win it or
    /// both are dead.
    @Test("a leader and a step key on one chord read alike")
    func leaderAndStepAgree() throws {
        let passed = SystemShortcuts.map.filter {
            $0.value.sequenceTier != .swallowed
        }
        #expect(!passed.isEmpty)
        for (combo, shortcut) in passed {
            let text = try #require(combo.comboString())
            let leader = KeyBinding(combo: text, kind: .sequence)
            let asLeader = ConflictSeverity.of(
                try conflict(leader),
                disabled: [],
                tapRefused: false
            )
            let asStep = ConflictSeverity.ofStep(on: shortcut)
            #expect(asLeader.isDead == asStep.isDead, "\(text)")
            #expect(
                (asLeader == .winsFromMacOS(shortcut))
                    == (asStep == .takesFromMacOS(shortcut)),
                "\(text)"
            )
        }
        #expect(ConflictSeverity.ofStep(on: .forceQuit) == .dead(.forceQuit))
        #expect(
            ConflictSeverity.ofStep(on: .spotlight)
                == .takesFromMacOS(.spotlight)
        )
    }

    /// A sided row the keyboard tap answers is decided like a
    /// leader; with sides not told apart it is a Carbon hotkey.
    @Test("a sided row reads by the path that answers it")
    func sidedRowReadsItsPath() throws {
        let sided = row("rctrl+up")
        for (sides, dead) in [(true, false), (false, true)] {
            let found = try conflict(sided, sides: sides)
            #expect(
                ConflictSeverity.of(found, disabled: [], tapRefused: false)
                    .isDead == dead
            )
        }
    }

    /// #3136: with Accessibility lost or the tap refused, macOS
    /// answers ⌘⇥ and ⌘Space again, and the row says so.
    @Test("a refused tap reads every chord macOS answers as dead")
    @MainActor
    func refusedTapIsDead() throws {
        for (combo, shortcut) in [
            ("command+tab", SystemShortcut.appSwitcher),
            ("command+shift+tab", .appSwitcher),
            ("command+space", .spotlight),
        ] {
            let binding = row(combo)
            for refused in [false, true] {
                var system = SystemShortcutState.unread
                system.tapRefused = refused
                let reading = ConflictText.reading(
                    for: binding,
                    in: [binding],
                    config: GuiConfig(),
                    system: system,
                    sides: false
                )
                #expect(
                    reading?.severity
                        == (refused
                            ? .dead(shortcut) : .winsFromMacOS(shortcut)),
                    "\(combo), refused \(refused)"
                )
            }
        }
    }

    /// With Spotlight's shortcut off the row takes nothing, and
    /// without the tap it lives only until that comes back on.
    @Test("Spotlight switched off leaves a ⌘Space row nothing to say")
    func spotlightOff() throws {
        let found = try conflict(row("command+space"))
        for (refused, expected) in [
            (false, nil), (true, .dormant(.spotlight)),
        ] as [(Bool, ConflictSeverity?)] {
            #expect(
                ConflictText.severity(
                    of: found,
                    disabled: [.spotlight],
                    tapRefused: refused
                ) == expected
            )
        }
    }

    /// Moved to another chord, Spotlight leaves ⌘Space to Carbon:
    /// the GUI's reading and the manager's routing are one rule.
    @Test("a moved Spotlight counts as off for a ⌘Space row")
    func spotlightMoved() {
        let moved = SymbolicHotkeyEntry(
            enabled: true,
            combo: KeyCombo.parse("option+space")
        )
        let state = SystemShortcutState.live { $0 == 64 ? moved : nil }
        #expect(state.disabled.contains(.spotlight))
        #expect(
            !SystemShortcutState.live { _ in nil }.disabled
                .contains(.spotlight)
        )
    }

    /// A leader has no Carbon fallback: without the tap it is dead on
    /// a chord a Carbon row would share or win.
    @Test("a refused tap reads a leader as dead")
    func refusedLeaderIsDead() throws {
        let found = try conflict(
            KeyBinding(combo: "control+space", kind: .sequence)
        )
        #expect(
            ConflictSeverity.of(found, disabled: [], tapRefused: true).isDead
        )
    }

    /// The model's half: what the row's text is told of the grant.
    @Test("a lost grant reaches the rows' reading and the banner")
    @MainActor
    func lostGrantReachesTheReading() throws {
        LocalizationManager.shared.select("en")
        let model = makeTestModel()
        model.config.layers[0].bindings = [row("command+tab")]
        #expect(!model.systemShortcutState().tapRefused)
        model.warnIfAnyConflict()
        let held = try #require(model.keybindingWarning)
        model.coreHold = .notStarted
        #expect(model.systemShortcutState().tapRefused)
        model.coreHold = .permissionMissing
        #expect(model.systemShortcutState().tapRefused)
        model.warnIfAnyConflict()
        let lost = try #require(model.keybindingWarning)
        #expect(held != lost)
        #expect(lost.contains("macOS answers it first"))
        // Two conflicts: each names its own in the list.
        model.config.layers[0].bindings = [
            row("command+tab"), row("command+space"),
        ]
        model.warnIfAnyConflict()
        let both = try #require(model.keybindingWarning)
        model.coreHold = .running
        model.warnIfAnyConflict()
        #expect(model.keybindingWarning != both)
    }

    /// Refused with management running, as an older macOS may.
    @Test("a tap macOS refused reaches the rows' reading")
    @MainActor
    func refusalReachesTheReading() throws {
        let model = makeTestModel()
        model.coreHold = .running
        #expect(!model.systemShortcutState().tapRefused)
        model.core.keys.makeKeyboardTap = { _, _, _ in nil }
        model.core.keys.retryKeyboardTap()
        model.core.keys.bind(MacOSChords.switcher, ref: 1)
        #expect(model.core.keys.tapIsRefused)
        #expect(model.systemShortcutState().tapRefused)
    }
}
