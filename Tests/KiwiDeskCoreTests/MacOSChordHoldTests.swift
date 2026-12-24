import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
import os

@testable import KiwiDeskCore

/// Who else holds a chord macOS answers first (#3136): KiwiHub's
/// back key while its Windows side is key, and an open recorder.
@Suite("KiwiHub and the recorder hold macOS's chords (#3136)", .serialized)
@MainActor
struct MacOSChordHoldTests {
    private func combo(_ text: String) throws -> KeyCombo {
        try #require(KeyCombo.parse(text))
    }

    /// What KiwiHub's footer reads to leave a hint unlit (#4267).
    @Test("the layer's chords are the current layer's, side-blind")
    func layerChords() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("ctrl+alt+cmd+right"), ref: 1)
        rig.manager.bind(try combo("lcmd+left"), ref: 2)
        #expect(
            rig.manager.layerChords == [
                try combo("ctrl+alt+cmd+right"), try combo("cmd+left"),
            ]
        )
        rig.manager.modifierSides = true
        #expect(
            rig.manager.layerChords == [try combo("ctrl+alt+cmd+right")]
        )
        rig.manager.defineLayer("other", bindings: [:])
        _ = rig.manager.switchLayer("other")
        #expect(rig.manager.layerChords.isEmpty)
    }

    // MARK: - KiwiHub's back key

    @Test("KiwiHub's back key is taken while it shows, and only ⇧⌘⇥")
    func backKey() throws {
        let rig = MacOSChordRig()
        var heard: [Bool] = []
        rig.manager.onKiwiHubBack = { heard.append($0) }
        rig.manager.bind(try combo("cmd+tab"), ref: 1)
        let opener = try #require(rig.rows.first?.id)
        rig.manager.takeBackChord(try combo("alt+shift+tab"))
        #expect(rig.taken == [MacOSChords.switcher])
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        #expect(rig.taken == [MacOSChords.switcher, MacOSChords.switcherBack])
        // A press already on its way to the main actor still counts.
        #expect(rig.rows.contains { $0.id == opener })
        rig.manager.tapFire(KeyboardTap.kiwiHubBackID)
        rig.manager.tapFire(KeyboardTap.kiwiHubBackRepeatID)
        #expect(heard == [false, true])
        rig.manager.takeBackChord(nil)
        #expect(rig.taken == [MacOSChords.switcher])
        rig.manager.tapFire(KeyboardTap.kiwiHubBackID)
        rig.manager.tapFire(KeyboardTap.kiwiHubBackRepeatID)
        #expect(heard.count == 2)
    }

    /// Held, ⇧⌘⇥ steps on as ⇧⌥⇥ does in the panel; the opener
    /// keeps Carbon's one step per press.
    @Test("only the back key's repeats fire, and every one is taken")
    func backKeyRepeats() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("cmd+tab"), ref: 1)
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        let opener = try #require(
            rig.rows.first { $0.id != KeyboardTap.kiwiHubBackID }?.id
        )
        let fired = OSAllocatedUnfairLock<[UInt32]>(initialState: [])
        let tap = KeyboardTap.unstarted(
            consumers: [.sides],
            fire: { id in fired.withLock { $0.append(id) } },
            clock: { 0 },
            scheduleLapse: { _, _ in }
        )
        tap.setRows(KeyboardTapRows(sides: rig.rows))
        for flags in [CGEventFlags.maskCommand, [.maskCommand, .maskShift]] {
            for repeated in [false, true] {
                let press = try #require(
                    CGEvent(
                        keyboardEventSource: nil,
                        virtualKey: CGKeyCode(kVK_Tab),
                        keyDown: true
                    )
                )
                press.flags = flags
                press.setIntegerValueField(
                    .keyboardEventAutorepeat,
                    value: repeated ? 1 : 0
                )
                #expect(tap.handledForTesting(.keyDown, press))
            }
        }
        #expect(
            fired.withLock { $0 } == [
                opener, KeyboardTap.kiwiHubBackID,
                KeyboardTap.kiwiHubBackRepeatID,
            ]
        )
    }

    /// New rows close the tap's open sequence without a decision.
    @Test("taking the back key closes an open sequence's panel")
    func backKeyClosesASequence() {
        let rig = MacOSChordRig()
        var closed = 0
        rig.manager.onSequenceProgress = { if $0 == nil { closed += 1 } }
        rig.manager.sequenceOpen = true
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        #expect(!rig.manager.sequenceOpen)
        #expect(closed == 1)
    }

    @Test("System Settings leaving the front re-reads Spotlight, once")
    func settingsWatch() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("cmd+space"), ref: 1)
        #expect(rig.taken == [MacOSChords.spotlight])
        let center = NotificationCenter()
        func watch(_ act: @escaping @MainActor () -> Void)
            -> AppLeftFrontWatch
        {
            AppLeftFrontWatch(
                bundleID: MacOSChords.systemSettings,
                center: center,
                left: { $0.userInfo?["id"] as? String },
                then: act
            )
        }
        rig.manager.watchSystemSettings(watch)
        rig.spotlight = SymbolicHotkeyEntry(enabled: false)
        let left = NSWorkspace.didDeactivateApplicationNotification
        center.post(
            name: left,
            object: nil,
            userInfo: ["id": "com.apple.finder"]
        )
        #expect(rig.taken == [MacOSChords.spotlight])
        center.post(
            name: left,
            object: nil,
            userInfo: ["id": "com.apple.systempreferences"]
        )
        #expect(rig.taken.isEmpty)
    }

    @Test("a layer binding ⇧⌘⇥ keeps it from KiwiHub")
    func backKeyYieldsToABinding() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("cmd+shift+tab"), ref: 1)
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        #expect(rig.rows.count == 1)
        #expect(!rig.rows.contains { $0.id == KeyboardTap.kiwiHubBackID })
    }

    /// Sides told apart, a sided row wins its side alone, so KiwiHub
    /// keeps the other; off, the row answers both.
    @Test("a sided ⇧⌘⇥ leaves KiwiHub its other side")
    func sidedBindingSharesTheBackKey() throws {
        for sides in [true, false] {
            let rig = MacOSChordRig()
            rig.manager.modifierSides = sides
            rig.manager.bind(try combo("rcmd+shift+tab"), ref: 1)
            rig.manager.takeBackChord(MacOSChords.switcherBack)
            #expect(
                rig.rows.contains { $0.id == KeyboardTap.kiwiHubBackID }
                    == sides
            )
        }
    }

    @Test("a suspended manager leaves the back key to macOS")
    func suspendedLeavesTheBackKey() {
        let rig = MacOSChordRig()
        rig.manager.suspend()
        rig.manager.takeBackChord(MacOSChords.switcherBack)
        #expect(rig.rows.isEmpty)
        rig.manager.resume()
        #expect(rig.taken == [MacOSChords.switcherBack])
        // A reload under an open recorder re-arms the tap.
        rig.manager.suspend()
        rig.manager.activate(rig.manager.currentLayer)
        #expect(rig.rows.isEmpty)
    }

    @Test("the key window's back key reaches the manager")
    func backKeyIsRead() {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-chords-\(UUID().uuidString)")
        )
        var reading: OwnKeyWindowReading? = OwnKeyWindowReading(
            number: 3,
            isDialog: false,
            floatsOverWindows: true,
            isKiwiHub: true,
            kiwiHubSide: .windows,
            kiwiHubBack: MacOSChords.switcherBack
        )
        core.eventLoop.ownKeyWindow = { reading }
        core.ownKeyWindowDidChange()
        #expect(core.keys.macOSChords.back == MacOSChords.switcherBack)
        reading = nil
        core.ownKeyWindowDidChange()
        #expect(core.keys.macOSChords.back == nil)
    }

    // MARK: - The recorder

    @Test("a recorder hears the chords, sides included, while it is open")
    func recorderHears() throws {
        let rig = MacOSChordRig()
        var heard: [KeyCombo] = []
        rig.manager.recordMacOSChords { heard.append($0) }
        // Not suspended: no recorder is open.
        #expect(rig.rows.isEmpty)
        rig.manager.recordMacOSChords(nil)
        rig.manager.suspend()
        #expect(rig.rows.isEmpty)
        rig.manager.recordMacOSChords { heard.append($0) }
        #expect(rig.taken == MacOSChords.all)
        let held = HotkeyModifiers.command
            .union(.side(.right, of: .command))
        let row = try #require(
            SideTapRow.match(
                rig.rows,
                keyCode: UInt32(kVK_Tab),
                held: held
            )
        )
        rig.manager.tapFire(row.id)
        #expect(heard == [try combo("rcmd+tab")])
        // A reload under an open recorder keeps it hearing.
        rig.manager.activate(rig.manager.currentLayer)
        #expect(rig.taken == MacOSChords.all)
        rig.manager.recordMacOSChords(nil)
        #expect(rig.rows.isEmpty)
        rig.manager.tapFire(row.id)
        #expect(heard.count == 1)
    }

    @Test("a stop takes them from an open recorder too")
    func stopEndsTheRecorder() {
        let rig = MacOSChordRig()
        rig.manager.suspend()
        rig.manager.recordMacOSChords { _ in }
        rig.manager.yieldMacOSChords()
        #expect(rig.rows.isEmpty)
    }

    @Test("a recorder asking while nothing is suspended drops no row")
    func liveRowsSurvive() throws {
        let rig = MacOSChordRig()
        rig.manager.bind(try combo("cmd+tab"), ref: 1)
        rig.manager.recordMacOSChords { _ in }
        #expect(rig.taken == [MacOSChords.switcher])
    }

    @Test("resuming ends it without the recorder letting go")
    func resumeEndsIt() {
        let rig = MacOSChordRig()
        rig.manager.suspend()
        rig.manager.recordMacOSChords { _ in }
        #expect(rig.manager.recordsMacOSChords)
        rig.manager.resume()
        #expect(rig.rows.isEmpty)
        rig.manager.suspend()
        #expect(rig.rows.isEmpty)
        #expect(!rig.manager.recordsMacOSChords)
    }

    @Test("a chord's event flags read back as its modifiers")
    func flagsRoundTrip() {
        for form in MacOSChords.sidedForms {
            #expect(
                HotkeyModifiers.held(by: form.modifiers.eventFlags)
                    == form.modifiers
            )
        }
        #expect(MacOSChords.sidedForms.count == 15)
    }
}
