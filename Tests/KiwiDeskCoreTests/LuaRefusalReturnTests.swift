import Foundation
import Testing

@testable import KiwiDeskCore

/// A refused Lua call returns `nil, message`; a success returns what
/// it did before (#3830). Read from a real VM, through `select('#')`
/// so a count of values is asserted, not only the first one.
@Suite("Lua refusal returns its message")
@MainActor
struct LuaRefusalReturnTests {
    private func makeCore() -> (KiwiCore, LogBox) {
        let core = makeTestCore()
        core.loadConfig()
        let log = LogBox()
        core.onLog = { log.lines.append($0) }
        return (core, log)
    }

    /// Runs `call` and reads back the count of values it returned,
    /// the first value and the second.
    private func returns(
        of call: String,
        in core: KiwiCore
    ) throws -> (count: LuaValue, first: LuaValue, second: LuaValue) {
        let lua = try #require(core.lua)
        let chunk = """
            local function pack(...)
                return select('#', ...), ...
            end
            n, a, b = pack(\(call))
            """
        let result = lua.run(chunk)
        if case .failure(let error) = result {
            Issue.record("\(call): \(error)")
        }
        return (lua.global("n"), lua.global("a"), lua.global("b"))
    }

    @Test("a dispatched command's refusal returns nil plus its message")
    func registerRefusal() throws {
        let (core, log) = makeCore()
        let call = "KiwiDesk.set_gap_global('wide')"
        let r = try returns(of: call, in: core)
        let expected = try #require(
            core.execute(
                "set_gap_global",
                args: [.string("wide")]
            ).error
        )
        #expect(r.count == .number(2))
        #expect(r.first == .none)
        #expect(r.second == .string(expected))
        #expect(
            log.lines.contains("set_gap_global [\"wide\"]: \(expected)")
        )
    }

    @Test("a success returns what it returned before")
    func successUnchanged() throws {
        let (core, _) = makeCore()
        let bare = try returns(
            of: "KiwiDesk.set_gap_global(8)",
            in: core
        )
        #expect(bare.count == .number(0))
        let state = try returns(of: "KiwiDesk.get_state()", in: core)
        #expect(state.count == .number(1))
        if case .table = state.first {
        } else {
            Issue.record("get_state returned \(state.first)")
        }
        let bound = try returns(
            of: "KiwiDesk.bind('cmd+alt+k', function() end)",
            in: core
        )
        #expect(bound.count == .number(0))
    }

    /// Each hand-registered verb, called wrong, with the message it
    /// returns and the line it logs.
    private static let handRefusals: [(String, String, String)] = [
        (
            "KiwiDesk.bind('nope')", "bind",
            "expected combo and function"
        ),
        (
            "KiwiDesk.define_layer(1)", "define_layer",
            "expected name and table"
        ),
        (
            "KiwiDesk.define_sequence('nope')", "define_sequence",
            "expected leader and table"
        ),
        (
            "KiwiDesk.switch_layer()", "switch_layer",
            "expected layer name"
        ),
        (
            "KiwiDesk.switch_layer('no_such_layer')", "switch_layer",
            "unknown layer: no_such_layer"
        ),
        (
            "KiwiDesk.on('no_such_event', function() end)", "on",
            "expected event name and function"
        ),
        ("KiwiDesk.exec('')", "exec", "expected a command string"),
    ]

    @Test("every hand-registered verb's refusal returns its message")
    func handRegisteredRefusals() throws {
        let (core, log) = makeCore()
        for (call, verb, message) in Self.handRefusals {
            let r = try returns(of: call, in: core)
            #expect(r.count == .number(2), Comment(rawValue: call))
            #expect(r.first == .none, Comment(rawValue: call))
            #expect(r.second == .string(message), Comment(rawValue: call))
            #expect(
                log.lines.contains("\(verb)(): \(message)"),
                Comment(rawValue: call)
            )
        }
    }
}

@MainActor
private final class LogBox {
    var lines: [String] = []
}
