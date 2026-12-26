import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The Clipboard history card's menus and lines, from plain values
/// (#4167); `ClipboardHistoryPageTests` drives a history.
@Suite("Clipboard history card (#4167)")
@MainActor
struct ClipboardHistoryLineTests {
    // MARK: Values

    @Test("a value between the steps joins them in size order")
    func options() {
        #expect(
            ClipboardSizes.options(ClipboardSizes.historySteps, holding: 750)
                == [250, 500, 750, 1_000, 5_000, 0]
        )
        for held in ClipboardSizes.historySteps {
            #expect(
                ClipboardSizes.options(
                    ClipboardSizes.historySteps,
                    holding: held
                ) == ClipboardSizes.historySteps
            )
        }
        let names = [250, 1_000, 1_001, 5_000, 0].map(ClipboardSizes.megabytes)
        #expect(Set(names).count == names.count)
    }

    @Test("a size is in the app's language, not the Mac's")
    func sizes() {
        defer { LocalizationManager.shared.select("en") }
        // French has its own unit, so no Mac's language passes both.
        for (locale, small, limit) in [
            ("en", "103 bytes", "1 GB"), ("fr", "103 octets", "1 Go"),
        ] {
            LocalizationManager.shared.select(locale)
            let written = [
                ClipboardSizes.bytes(103), ClipboardSizes.megabytes(1_000),
            ].map { $0.replacing(/\s/, with: " ") }
            #expect(written == [small, limit])
        }
    }

    @Test("only a shorter time or a smaller limit is stricter")
    func stricter() {
        var held = ClipboardSettings()
        func strict(_ change: ClipboardSettingChange) -> Bool {
            change.isStricter(than: held)
        }
        #expect(strict(.removeAfter(.day)) && !strict(.removeAfter(.month)))
        #expect(strict(.historyLimit(500)))
        #expect(!strict(.historyLimit(5_000)) && !strict(.historyLimit(0)))
        #expect(!strict(.skipLargerThan(10)))
        #expect(!strict(.recordsRemoteCopies(false)))
        held.historyLimit = 0
        #expect(strict(.historyLimit(5_000)))
    }

    @Test("a value nobody has read greys, and Clear History stays")
    func unknownValues() {
        let gates = ClipboardHistoryGates(
            isOn: true,
            problem: nil,
            knowsSettings: false
        )
        for key in KiwiHubRowOrder.clipboard {
            #expect(
                (gates.inertReason(for: key) == nil)
                    == (key == .clipboard(.clear))
            )
        }
    }

    // MARK: Lines

    @Test("the card's head names the state and the act that may end it")
    func statusLine() {
        LocalizationManager.shared.select("en")
        func line(
            _ recording: ClipboardRecordingState,
            isOn: Bool = true,
            problem: ClipboardSettingsFailure? = nil,
            reason: ClipboardReading.Reason? = nil,
            knows: Bool = true
        ) -> ClipboardHistoryStatus.Line? {
            var state = ClipboardPageState()
            state.problem = problem
            state.reason = reason
            state.knowsSettings = knows
            return ClipboardHistoryStatus.line(
                isOn: isOn,
                recording: recording,
                state: state
            )
        }
        #expect(line(.recording) == nil)
        #expect(line(.off, isOn: false)?.text.contains("Clipboard") == true)
        #expect(line(.stopped)?.text == ClipboardHistoryWords.stopped)
        #expect(line(.unavailable, reason: .key)?.acts == [.retry])
        #expect(line(.unavailable, reason: .config)?.acts == [])
        #expect(
            line(.unavailable, problem: .unreadable, knows: false)?.acts
                == [.retry, .useDefaults]
        )
        #expect(
            line(.unavailable, problem: .unreadable)?.acts
                == [.retry, .saveAgain]
        )
        // Never read and not running: nothing is offered unasked.
        #expect(
            line(.stopped, problem: .unreadable, knows: false)?.acts == []
        )
        #expect(line(.recording, problem: .unreadable)?.acts == [.saveAgain])
        #expect(
            line(.unavailable, problem: .newerFormat)
                == .init(text: ClipboardHistoryWords.newerStopped)
        )
        #expect(line(.favoritesFillLimit) != nil)
    }

    @Test("a failure stands only while it is true")
    func sideNote() {
        LocalizationManager.shared.select("en")
        func note(
            isOn: Bool,
            _ failure: ClipboardPageFailure? = nil,
            owes: Bool = false
        ) -> String? {
            var state = ClipboardPageState()
            state.failure = failure
            state.owesDelete = owes
            return ClipboardSideNotes.note(isOn: isOn, state: state)?.text
        }
        #expect(note(isOn: false) == ClipboardHistoryWords.offNote)
        #expect(note(isOn: true) == nil)
        #expect(note(isOn: true, .turnOn) == nil)
        #expect(
            note(isOn: true, .turnOff)
                == ClipboardHistoryWords.failure(.turnOff)
        )
        #expect(note(isOn: false, .turnOff) == ClipboardHistoryWords.offNote)
        #expect(
            note(isOn: false, owes: true) == ClipboardHistoryWords.leftOver
        )
    }

    @Test("both readers of the one change slot are called")
    func fanOut() throws {
        let wiring = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/AppDelegate+KiwiHub.swift"
            )
        )
        let slot = try #require(
            wiring.components(separatedBy: "core.onClipboardChange = {")
                .dropFirst().first?.components(separatedBy: "}").first
        )
        #expect(slot.contains("jumpPanel?.clipboardChanged()"))
        #expect(slot.contains("model.clipboardChanged()"))
    }
}
