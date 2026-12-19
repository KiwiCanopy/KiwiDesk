import Foundation
import Testing

/// Every verb registered into Lua refuses through the shared path
/// that returns `nil, message` (#3830): `KiwiCore.refusal` for a
/// hand-registered verb, `.refused` only in the dispatcher's loop.
/// A refusal that only logs compiles and returns a bare `nil`, which
/// `LuaRefusalReturnTests` sees only for the verbs it lists; this
/// scan reads every `lua.register` site in Core, so a new verb is
/// held too.
///
/// Stated limits: it finds a site by the receiver spelled `lua`, and
/// it proves a body REACHES the path, not that every refusal in it
/// does. A refusal decided in a callee and only logged there is
/// invisible to it; lua.md carries that obligation, and a callee
/// such as `ExecLauncher` hands its refusal up as a typed result. The second
/// clause catches one shape of a missed refusal, a `verb(): …` line
/// logged by hand.
@Suite("Lua refusals take the shared path", .tags(.census))
struct LuaRefusalPathTests {
    /// Registered verbs that refuse nothing, with the reason.
    private static let refusesNothing: [String: String] = [
        "open_settings": "takes no arguments",
        "__report_unknown": "internal to the typo guard (#3830)",
    ]

    /// The hand-registered verbs #3830 names, so a renamed or
    /// dropped site reds rather than shrinking the scan.
    private static let named = [
        "bind", "define_layer", "define_sequence", "switch_layer",
        "on", "exec",
    ]

    /// The dispatcher loop's site, the one that refuses with a bare
    /// `.refused`: it logs its own line, with the call's arguments
    /// (#3033).
    private static let dispatcherSite = "luaName"

    private struct Site {
        let verb: String
        let body: String
    }

    private func sources() throws -> [String] {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
        return try SourceScan.censusSources(under: root)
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
        for site in sites where Self.refusesNothing[site.verb] == nil {
            let needle =
                site.verb == Self.dispatcherSite
                ? "return .refused(" : "Self.refusal("
            #expect(
                site.body.contains(needle),
                Comment(rawValue: site.verb)
            )
            if site.verb != Self.dispatcherSite {
                #expect(
                    !site.body.contains(".refused("),
                    Comment(rawValue: "unlogged refusal: \(site.verb)")
                )
            }
        }
        for verb in Self.named + [Self.dispatcherSite] {
            #expect(
                sites.contains { $0.verb == verb },
                Comment(rawValue: "no site: \(verb)")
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
