import Foundation
import Testing

/// Every verb registered into Lua refuses through the shared path
/// that returns `nil, message` (#3830): `KiwiCore.refusal` for a
/// hand-registered verb, `.refused` for the dispatched ones. A
/// refusal that only logs compiles and returns a bare `nil`, which
/// `LuaRefusalReturnTests` sees only for the verbs it lists; this
/// scan reads every `lua.register` site, so a new verb is held too.
///
/// Stated limit: it proves a body REACHES the path, not that every
/// refusal in it does. The second clause catches the usual shape
/// of a missed one, a `verb(): …` line logged by hand.
@Suite("Lua refusals take the shared path")
struct LuaRefusalPathTests {
    /// Registered verbs that refuse nothing, with the reason.
    private static let refusesNothing: [String: String] = [
        "open_settings": "takes no arguments",
        "__report_unknown": "internal to the typo guard (#3830)",
    ]

    private struct Site {
        let verb: String
        let body: String
    }

    private func sources() throws -> [String] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore/Lua")
        return try SourceScan.swiftSources(under: root)
            .map { try SourceScan.strippedSource(at: $0) }
    }

    private func sites() throws -> [Site] {
        var found: [Site] = []
        for source in try sources() {
            let text = Array(source)
            let marker = Array("lua.register")
            var i = 0
            while i + marker.count <= text.count {
                guard Array(text[i..<(i + marker.count)]) == marker
                else {
                    i += 1
                    continue
                }
                var cursor = i + marker.count
                let args = SourceScan.balanced(
                    text,
                    from: &cursor,
                    open: "(",
                    close: ")"
                )
                let body = SourceScan.balanced(
                    text,
                    from: &cursor,
                    open: "{",
                    close: "}"
                )
                guard let args, let body else {
                    Issue.record("unreadable lua.register site")
                    i += marker.count
                    continue
                }
                found.append(Site(verb: Self.verb(args), body: body))
                i = cursor
            }
        }
        return found
    }

    /// The first string literal of the arguments, or the bare first
    /// argument for the dispatcher's loop (`luaName`).
    private static func verb(_ args: String) -> String {
        if args.hasPrefix("\""),
            let end = args.dropFirst().firstIndex(of: "\"")
        {
            return String(args[args.index(after: args.startIndex)..<end])
        }
        return String(args.prefix { $0 != "," })
    }

    @Test("each registered verb's body reaches the refusal path")
    func bodiesReachThePath() throws {
        let sites = try sites()
        // bind, define_layer, define_sequence, switch_layer, on,
        // exec, open_settings, __report_unknown and the loop.
        #expect(sites.count >= 9)
        for site in sites where Self.refusesNothing[site.verb] == nil {
            #expect(
                site.body.contains("Self.refusal(")
                    || site.body.contains("return .refused("),
                Comment(rawValue: site.verb)
            )
        }
        for verb in Self.refusesNothing.keys {
            #expect(
                sites.contains { $0.verb == verb },
                Comment(rawValue: "stale exemption: \(verb)")
            )
        }
    }

    @Test("no refusal line is logged beside the path")
    func noHandLoggedRefusal() throws {
        let sources = try sources()
        #expect(!sources.isEmpty)
        let pattern = try Regex(#"onLog\(\s*"[A-Za-z_.]+\(\):"#)
        for source in sources {
            #expect(
                source.firstMatch(of: pattern) == nil,
                Comment(rawValue: String(source.prefix(80)))
            )
        }
    }
}
