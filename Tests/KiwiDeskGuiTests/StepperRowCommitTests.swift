import AppKit
import Observation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A number field writes only what was typed into it: a value the
/// row cannot reach, set by Lua or the CLI, survives the field being
/// focused and left (#4385).
///
/// Main-actor spend: one or two hosted rows in an offscreen window
/// per attempt, run-loop spins until each awaited state.
@Suite("A number field writes only an edit (#4385)", .serialized)
@MainActor
struct StepperRowCommitTests {
    @Observable
    @MainActor
    final class Stored {
        var value: Int
        @ObservationIgnored var writes = 0
        init(_ value: Int) { self.value = value }

        /// A row over 1…10, its writes counted.
        var row: some View {
            StepperRow(
                label: "Master count",
                value: Binding(
                    get: { self.value },
                    set: {
                        self.writes += 1
                        self.value = $0
                    }
                ),
                in: 1...10
            )
        }
    }

    @Test("an untouched value past the row's limit stays")
    func untouchedValueStays() throws {
        let writes = try HostedSettingsFields.retrying {
            let stored = Stored(12)
            let hosted = try HostedSettingsFields(
                stored.row,
                model: makeTestModel()
            )
            defer { hosted.window.orderOut(nil) }
            hosted.focus()
            hosted.request()
            let untouched = stored.writes
            // The same request does reach this field: with no pass
            // in between, a typed number is written at the limit.
            hosted.type("15")
            hosted.request()
            return stored.value == 10 ? untouched : nil
        }
        #expect(writes == 0)
    }

    @Test("leaving the field writes nothing either")
    func blurStays() throws {
        let left = try HostedSettingsFields.retrying { () -> Stored? in
            let left = Stored(12)
            let next = Stored(12)
            let hosted = try HostedSettingsFields(
                VStack {
                    left.row
                    next.row
                },
                count: 2,
                model: makeTestModel()
            )
            defer { hosted.window.orderOut(nil) }
            // A written number proves the first field's focus.
            hosted.focus(0)
            hosted.type("15")
            hosted.request()
            guard left.value == 10 else { return nil }
            // Back past the limit from outside, the field following.
            let field = hosted.fields[0]
            HostedSettingsFields.spin { field.stringValue == "10" }
            left.value = 12
            HostedSettingsFields.spin { field.stringValue == "12" }
            guard field.currentEditor() != nil else { return nil }
            left.writes = 0
            // The second field answering proves the first was left.
            hosted.focus(1)
            hosted.type("15")
            hosted.request()
            guard next.value == 10 else { return nil }
            hosted.host.layoutSubtreeIfNeeded()
            HostedSettingsFields.pass()
            return left
        }
        #expect(left.writes == 0)
        #expect(left.value == 12)
    }

    @Test("leaving the field writes a typed number")
    func blurWritesAnEdit() throws {
        let stored = Stored(12)
        let hosted = try HostedSettingsFields(
            stored.row,
            model: makeTestModel()
        )
        defer { hosted.window.orderOut(nil) }
        // A focus that came and went before the typing blurs with
        // nothing to write, so the field is entered again.
        try HostedSettingsFields.retrying {
            hosted.focus()
            hosted.type("15")
            hosted.window.makeFirstResponder(nil)
            for _ in 0..<20 where stored.value != 10 {
                HostedSettingsFields.pass()
            }
            return stored.value == 10 ? () : nil
        }
        #expect(stored.writes == 1)
    }
}
