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
        let (untouched, stored) = try HostedSettingsFields.retrying {
            wait -> (Int, Stored)? in
            let stored = Stored(12)
            let hosted = try HostedSettingsFields(
                stored.row,
                model: makeTestModel()
            )
            defer { hosted.window.orderOut(nil) }
            #expect(hosted.fields[0].stringValue == "12")
            hosted.focus(wait: wait)
            hosted.request()
            let untouched = stored.writes
            // The same request does reach this field: with no pass
            // in between, a typed number is written at the limit.
            hosted.type("15")
            hosted.request()
            return stored.writes > untouched ? (untouched, stored) : nil
        }
        #expect(untouched == 0)
        #expect(stored.value == 10)
    }

    @Test("leaving the field writes nothing either")
    func blurStays() throws {
        let left = try HostedSettingsFields.retrying { wait -> Stored? in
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
            hosted.focus(0, wait: wait)
            hosted.type("15")
            hosted.request()
            guard left.writes > 0 else { return nil }
            // Untouched again, in the turn that proved the focus:
            // past the limit, the field showing what is stored.
            left.value = 12
            hosted.type("12")
            left.writes = 0
            // The second field answering proves the first was left.
            hosted.focus(1, wait: wait)
            hosted.type("15")
            hosted.request()
            guard next.writes > 0 else { return nil }
            hosted.host.layoutSubtreeIfNeeded()
            HostedSettingsFields.pass()
            return left
        }
        #expect(left.writes == 0)
        #expect(left.value == 12)
    }

    @Test("leaving the field writes a typed number")
    func blurWritesAnEdit() throws {
        let stored = try HostedSettingsFields.retrying { wait -> Stored? in
            let stored = Stored(12)
            let hosted = try HostedSettingsFields(
                stored.row,
                model: makeTestModel()
            )
            defer { hosted.window.orderOut(nil) }
            hosted.focus(wait: wait)
            hosted.type("9")
            hosted.request()
            guard stored.writes > 0 else { return nil }
            stored.writes = 0
            // Left in the turn that proved the focus: a write that
            // stays out from here is the failure, not a retry.
            hosted.type("15")
            hosted.window.makeFirstResponder(nil)
            HostedSettingsFields.spin { stored.writes > 0 }
            return stored
        }
        #expect(stored.writes == 1)
        #expect(stored.value == 10)
    }
}
