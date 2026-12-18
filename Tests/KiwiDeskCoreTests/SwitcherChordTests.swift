import Foundation
import Testing

@testable import KiwiDeskCore

/// Setup's ⌘⇥ answer moves the last-app opener's own row and no
/// other (#3952): the row keeps its place, a refused tap puts the
/// seed's chord back, and a setup the user shaped is left alone.
@Suite("Setup moves KiwiHub to ⌘⇥ (#3952)", .serialized)
@MainActor
struct SwitcherChordTests {
    @MainActor
    private final class Rig {
        let core: KiwiCore
        var grants = true
        var tap: FakeKeyboardTap?

        init(_ change: (inout [KeyBinding]) -> Void = { _ in }) throws {
            core = makeTestCore(
                configDirectory:
                    testTemporaryDirectory
                    .appendingPathComponent(
                        "kiwi-switcher-\(UUID().uuidString)"
                    )
            )
            var config = GuiConfig()
            let layer = try #require(
                config.layers.firstIndex { $0.isDefault }
            )
            config.layers[layer].bindings = DefaultKeybindings.bindings(
                spaces: [SpaceID(1)],
                resizeStep: 50,
                base: .standard
            )
            change(&config.layers[layer].bindings)
            try core.guiConfigStore.save(config)
            core.keys.makeKeyboardTap = { [unowned self] consumers, fire, _ in
                guard grants else { return nil }
                tap = FakeKeyboardTap(consumers, fire)
                return tap
            }
            core.loadConfig()
            core.keys.macOSChords.yielded = false
        }

        var rows: [KeyBinding] {
            core.persistedGuiConfig()?.layers.first { $0.isDefault }?
                .bindings ?? []
        }

        var opener: String? {
            rows.first { $0.lua == KiwiHubSide.lastAppLua }?.combo
        }

        /// Whether the live tap takes ⌘⇥ ahead of macOS.
        var takesCommandTab: Bool {
            tap?.stopped == false
                && tap?.rows.contains {
                    $0.keyCode == MacOSChords.switcher.keyCode
                        && $0.modifiers == MacOSChords.switcher.modifiers
                } == true
        }
    }

    @Test("the two chords are ⌘⇥ and the seed's ⌥⇥")
    func combos() {
        #expect(
            KeyCombo.parse(SwitcherChord.commandTab.combo)
                == MacOSChords.switcher
        )
        #expect(
            SwitcherChord.seeded.combo
                == DefaultKeybindings.windowSwitcherLastAppRow().combo
        )
    }

    @Test("yes changes the one row in place, no changes it back")
    func movesInPlace() throws {
        let rig = try Rig()
        let before = rig.rows
        #expect(rig.core.switcherChord == .seeded)
        #expect(!rig.takesCommandTab)

        #expect(rig.core.moveSwitcher(to: .commandTab) == .moved)
        #expect(rig.core.switcherChord == .commandTab)
        #expect(rig.takesCommandTab)
        #expect(rig.rows.map(\.lua) == before.map(\.lua))
        let changed = zip(rig.rows, before).filter { $0 != $1 }
        #expect(changed.map(\.0.combo) == ["command+tab"])

        #expect(rig.core.moveSwitcher(to: .seeded) == .moved)
        #expect(rig.rows == before)
        #expect(!rig.takesCommandTab)
    }

    @Test("no on an untouched setup writes nothing")
    func noWritesNothing() throws {
        let rig = try Rig()
        let before = rig.rows
        #expect(rig.core.moveSwitcher(to: .seeded) == .moved)
        #expect(rig.rows == before)
    }

    @Test("a refused tap puts ⌥⇥ back")
    func refusalPutsBack() throws {
        let rig = try Rig()
        let before = rig.rows
        rig.grants = false
        #expect(rig.core.moveSwitcher(to: .commandTab) == .refused)
        #expect(rig.rows == before)
        #expect(rig.core.switcherChord == .seeded)
    }

    /// Settings hears of the row that moved and of no other answer.
    @Test("Core tells an open draft of a move")
    func tellsTheDraft() throws {
        let rig = try Rig()
        var told = 0
        rig.core.onRulesKept = { told += 1 }
        _ = rig.core.moveSwitcher(to: .seeded)
        #expect(told == 0)
        _ = rig.core.moveSwitcher(to: .commandTab)
        #expect(told == 1)
        _ = rig.core.moveSwitcher(to: .seeded)
        #expect(told == 2)
        rig.grants = false
        _ = rig.core.moveSwitcher(to: .commandTab)
        #expect(told == 2)
    }

    @Test("a file that takes no write is a failure")
    func failedWrite() throws {
        let rig = try Rig()
        let folder = rig.core.guiConfigStore.url.deletingLastPathComponent()
        let files = FileManager.default
        try files.setAttributes(
            [.posixPermissions: 0o500],
            ofItemAtPath: folder.path
        )
        defer {
            try? files.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: folder.path
            )
        }
        #expect(rig.core.moveSwitcher(to: .commandTab) == .failed)
        #expect(rig.opener == SwitcherChord.seeded.combo)
    }

    @Test("a setup the user shaped is not asked about")
    func leavesOthersAlone() throws {
        let shaped: [(inout [KeyBinding]) -> Void] = [
            { $0.removeAll { $0.lua == KiwiHubSide.lastAppLua } },
            { rows in
                for index in rows.indices
                where rows[index].lua == KiwiHubSide.lastAppLua {
                    rows[index].combo = "control+option+y"
                }
            },
            {
                $0.append(
                    KeyBinding(
                        combo: "cmd+tab",
                        lua: "KiwiDesk.toggle_floating()",
                        kind: .navigation
                    )
                )
            },
        ]
        for change in shaped {
            let rig = try Rig(change)
            let before = rig.rows
            #expect(rig.core.switcherChord == nil)
            #expect(rig.core.moveSwitcher(to: .commandTab) == .unavailable)
            #expect(rig.rows == before)
        }
    }

    @Test("a profile that speaks for either chord is not asked about")
    func profileSpeaks() throws {
        for chord in SwitcherChord.allCases {
            let rig = try Rig()
            try rig.core.profiles.save(
                Profile(
                    name: "Work",
                    monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                    spaceModes: [:],
                    settings: TilingSettings(),
                    layers: KeyLayerOverride(layers: [
                        KeyLayer(
                            name: KeyLayer.defaultName,
                            bindings: [
                                KeyBinding(
                                    combo: chord.combo,
                                    lua: "KiwiDesk.toggle_floating()"
                                )
                            ]
                        )
                    ])
                )
            )
            #expect(
                rig.core.profiles.allProfiles().map(\.name) == ["Work"]
            )
            let before = rig.rows
            #expect(rig.core.switcherChord == nil, "\(chord)")
            #expect(
                rig.core.moveSwitcher(to: .commandTab) == .unavailable,
                "\(chord)"
            )
            #expect(rig.rows == before, "\(chord)")
        }
    }

    @Test("a setup init.lua owns is not asked about")
    func luaOwnsIt() throws {
        let rig = try Rig()
        try "KiwiDesk.bind('alt+x', function() end)".write(
            to: rig.core.configURL,
            atomically: true,
            encoding: .utf8
        )
        #expect(rig.core.configHasForeignCode)
        #expect(rig.core.switcherChord == nil)
        #expect(rig.core.moveSwitcher(to: .commandTab) == .unavailable)
    }

    @Test("a Mac with either owner's setup has one")
    func hasSetup() throws {
        let empty = makeTestCore(
            configDirectory: testTemporaryDirectory.appendingPathComponent(
                "kiwi-nosetup-\(UUID().uuidString)"
            )
        )
        #expect(!empty.hasSetup)
        #expect(try Rig().core.hasSetup)
        // `init.lua` alone: one that takes the shortcuts, and one
        // that only listens.
        for lua in ["KiwiDesk.bind('alt+x', function() end)", "print(1)"] {
            let core = makeTestCore(
                configDirectory:
                    testTemporaryDirectory.appendingPathComponent(
                        "kiwi-luasetup-\(UUID().uuidString)"
                    )
            )
            try FileManager.default.createDirectory(
                at: core.configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try lua.write(
                to: core.configURL,
                atomically: true,
                encoding: .utf8
            )
            #expect(!core.guiConfigStore.exists)
            #expect(core.hasSetup, "\(lua)")
        }
    }
}
