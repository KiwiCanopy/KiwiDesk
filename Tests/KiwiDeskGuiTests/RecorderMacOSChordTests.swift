import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The recorder hears ⌘⇥, ⇧⌘⇥ and ⌘Space only through the keyboard
/// tap, since macOS answers them before the app's own monitor
/// (#3136, measured 2026-12-16), and it lets go of them however the
/// recording ends.
@Suite("The recorder takes macOS's chords (#3136)", .serialized)
@MainActor
struct RecorderMacOSChordTests {
    @MainActor private final class Taker {
        var hand: (@MainActor (KeyCombo) -> Void)?
        var outcomes: [ChordRecorder.Outcome] = []

        func start(
            _ recorder: ChordRecorder,
            sides: RecorderSides? = nil,
            held: Bool = false,
            hyper: Bool = false
        ) {
            recorder.commandHeld = { held }
            recorder.start(
                hyper: hyper,
                sides: sides,
                taps: true,
                macOSChords: { [weak self] in self?.hand = $0 },
                preview: { _ in },
                finish: { [weak self] in self?.outcomes.append($0) }
            )
        }

        var recorded: KeyCombo? {
            guard case .chord(let text)? = outcomes.first else { return nil }
            return KeyCombo.parse(text)
        }
    }

    private func combo(_ text: String) throws -> KeyCombo {
        try #require(KeyCombo.parse(text))
    }

    @Test(
        "a chord the tap took is recorded",
        arguments: ["cmd+tab", "cmd+shift+tab", "cmd+space"]
    )
    func records(_ text: String) throws {
        let recorder = ChordRecorder()
        defer { recorder.stop() }
        let taker = Taker()
        taker.start(recorder)
        let hand = try #require(taker.hand)
        hand(try combo(text))
        #expect(taker.recorded == (try combo(text)))
        #expect(taker.hand == nil)
    }

    /// The chords stay taken until ⌘ is up, or the next repeat of a
    /// held ⇥ would open macOS's switcher over Settings.
    @Test("a held chord is recorded once ⌘ is let go")
    func waitsForRelease() throws {
        let recorder = ChordRecorder()
        defer { recorder.stop() }
        let taker = Taker()
        taker.start(recorder, held: true)
        let hand = try #require(taker.hand)
        hand(try combo("cmd+shift+tab"))
        recorder.handle(.flagsChanged, keyCode: 56, flags: .command)
        #expect(taker.outcomes.isEmpty)
        #expect(taker.hand != nil)
        recorder.handle(.flagsChanged, keyCode: 55, flags: [])
        #expect(taker.recorded == (try combo("cmd+shift+tab")))
        #expect(taker.hand == nil)
    }

    /// Hyper counts as it was at the press, whichever key goes first.
    @Test("a waiting chord keeps the Hyper key it was pressed with")
    func hyperAtThePress() throws {
        let hyper = ChordRecorder.hyperCode
        for held in [true, false] {
            let recorder = ChordRecorder()
            defer { recorder.stop() }
            let taker = Taker()
            taker.start(recorder, held: true, hyper: true)
            let hand = try #require(taker.hand)
            let press = {
                _ = recorder.handle(.keyDown, keyCode: hyper, flags: .command)
            }
            if held { press() }
            hand(try combo("cmd+tab"))
            if held {
                recorder.handle(.keyUp, keyCode: hyper, flags: .command)
            } else {
                press()
            }
            recorder.handle(.flagsChanged, keyCode: 55, flags: [])
            #expect(
                taker.recorded
                    == (try combo(held ? "hyper+cmd+tab" : "cmd+tab"))
            )
        }
    }

    @Test("its side is kept while sides are told apart, dropped else")
    func sides() throws {
        for (sides, expected) in [
            (RecorderSides(), "rcmd+tab"), (nil, "cmd+tab"),
        ] as [(RecorderSides?, String)] {
            let recorder = ChordRecorder()
            defer { recorder.stop() }
            let taker = Taker()
            taker.start(recorder, sides: sides)
            let hand = try #require(taker.hand)
            hand(try combo("rcmd+tab"))
            #expect(taker.recorded == (try combo(expected)))
        }
    }

    @Test("cancel, a stop and losing the front let go")
    func letsGo() {
        let ends: [(String, @MainActor (ChordRecorder) -> Void)] = [
            ("escape", { _ = $0.handle(.keyDown, keyCode: 53, flags: []) }),
            ("stop", { $0.stop() }),
            (
                "deactivation",
                { _ in
                    NotificationCenter.default.post(
                        name: NSApplication.didResignActiveNotification,
                        object: nil
                    )
                }
            ),
        ]
        for (name, end) in ends {
            let recorder = ChordRecorder()
            defer { recorder.stop() }
            let taker = Taker()
            taker.start(recorder)
            #expect(taker.hand != nil, "\(name)")
            end(recorder)
            #expect(taker.hand == nil, "\(name)")
        }
    }

    /// The whole way from a page's coordinator to Core: a recording
    /// suspends the keys, and a closed window, which stops no
    /// recorder, resumes them (`windowWillClose`).
    @Test("the coordinator reaches Core, and a closed window lets go")
    func reachesCore() throws {
        let model = makeTestModel()
        let coordinator = RecorderCoordinator()
        coordinator.holdHotkeys(of: model)
        var heard: [KeyCombo] = []
        coordinator.claim(UUID()) {}
        #expect(model.core.keys.isSuspended)
        coordinator.takeMacOSChords { heard.append($0) }
        #expect(model.core.keys.recordsMacOSChords)
        #expect(heard.isEmpty)
        model.setRecorderArmed(false)
        #expect(!model.core.keys.recordsMacOSChords)
    }

    /// Every page with a recorder suspends the keys while it is
    /// armed, and the closed window resumes them.
    @Test("each recorder page holds the keys, and the window lets go")
    func pagesHoldTheKeys() throws {
        let settings = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
        for page in [
            // Shortcuts and Mouse & Trackpad both take its modifier.
            "Sections/ShortcutsLayerStrip.swift",
            "Components/Simple/SimpleShortcutCards.swift",
            "Components/KiwiVision/KiwiVisionLensPage.swift",
        ] {
            let source = try SourceScan.strippedSource(
                at: settings.appendingPathComponent(page)
            )
            #expect(
                source.contains("coordinator.holdHotkeys(of: model)"),
                "\(page)"
            )
        }
        let window = try SourceScan.strippedSource(
            at: settings.appendingPathComponent(
                "SettingsWindowController.swift"
            )
        )
        let close = try #require(
            window.components(separatedBy: "func windowWillClose(").last?
                .components(separatedBy: "\n    }").first
        )
        #expect(close.contains("model.setRecorderArmed(false)"))
    }

    /// The one recorder of key chords asks for them; the view's
    /// closure is private, so the argument is pinned by needle.
    @Test("the shortcut field hands the recorder the coordinator's door")
    func fieldIsWired() throws {
        let field = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Keybindings/"
                    + "Recorder/KeyRecorderField.swift"
            )
        )
        #expect(field.contains("macOSChords: coordinator.takeMacOSChords"))
    }
}
