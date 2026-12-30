import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk

/// A commit request goes out once per chain of calls (#2584): a gate
/// and the leave it calls both ask, and a second commit in one turn
/// would re-commit a renamed Space against its old name.
///
/// Main-actor spend: one or two hosted fields per attempt,
/// run-loop spins until each awaited state.
@Suite("A commit request goes out once per turn (#2584)")
@MainActor
struct CommitsOnSaveOnceTests {
    private final class Count { var commits = 0 }

    private struct Probe: View {
        let count: Count
        @FocusState private var focused: Bool
        @State private var text = ""

        var body: some View {
            TextField("", text: $text)
                .commitsOnSave($focused) { count.commits += 1 }
        }
    }

    /// Two fields, the first focused: only it answers a request.
    private struct Pair: View {
        let focused: Count
        let other: Count
        @FocusState private var first: Bool
        @FocusState private var second: Bool
        @State private var a = ""
        @State private var b = ""

        var body: some View {
            VStack {
                TextField("", text: $a)
                    .commitsOnSave($first) { focused.commits += 1 }
                TextField("", text: $b)
                    .commitsOnSave($second) { other.commits += 1 }
            }
        }
    }

    @Test("A request commits the focused field alone")
    func onlyTheFocusedField() throws {
        let (focused, other) = try HostedSettingsFields.retrying {
            wait -> (Count, Count)? in
            let focused = Count()
            let other = Count()
            let hosted = try HostedSettingsFields(
                // Unscoped, so it answers any model.
                Pair(focused: focused, other: other)
                    .environment(\.settingsCommitScope, nil),
                count: 2,
                model: makeTestModel()
            )
            defer { hosted.window.orderOut(nil) }
            let another = makeTestModel()
            hosted.focus(wait: wait)
            // A focus lost again in the wait commits too, and proves
            // nothing (#4484).
            focused.commits = 0
            other.commits = 0
            hosted.request()
            guard focused.commits > 0 else { return nil }
            focused.commits = 0
            another.commitFocusedField()
            return (focused, other)
        }
        #expect(focused.commits == 1)
        #expect(other.commits == 0)
    }

    @Test("Two requests in one chain commit once; the next turn again")
    func oncePerTurn() throws {
        let (chain, next) = try HostedSettingsFields.retrying {
            wait -> (Int, Int)? in
            let count = Count()
            let model = makeTestModel()
            let hosted = try HostedSettingsFields(
                Probe(count: count),
                model: model
            )
            defer { hosted.window.orderOut(nil) }
            @MainActor func answered() -> Bool {
                count.commits = 0
                hosted.request()
                defer { count.commits = 0 }
                return count.commits > 0
            }
            hosted.focus(wait: wait)
            guard answered() else { return nil }
            model.commitFocusedField()
            model.commitFocusedField()
            let chain = count.commits
            // The next turn; the focus is proven again after it.
            HostedSettingsFields.pass()
            guard answered() else { return nil }
            model.commitFocusedField()
            return (chain, count.commits)
        }
        #expect(chain == 1)
        #expect(next == 1)
    }

    /// Freed inside the turn, a model leaves its address to another,
    /// whose first request would read as a repeat (#4152).
    @Test("a model that committed lives until the turn ends")
    func identityHeld() {
        func maker(_ commits: Bool) -> () -> SettingsModel? {
            let model = makeTestModel()
            if commits {
                model.commitFocusedField()
            } else {
                // The same post, so the hold is the one difference.
                NotificationCenter.default.post(
                    name: .settingsCommitField,
                    object: model
                )
            }
            return { [weak model] in model }
        }
        let idle = maker(false)
        #expect(idle() == nil, "something else holds the model")
        let committed = maker(true)
        #expect(committed() != nil)
    }
}
