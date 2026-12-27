import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The actions of Settings and the status item's menu against the
/// dispatched verbs (#4188; `docs/design-decisions.md` ▸ *What the
/// GUI can do, the CLI can do*). Three rosters, each held to its
/// map both ways: the census rows that act, the act-word calls
/// Settings makes on its model and on Core, and the status menu's
/// selectors. `ActionRoutes.unscanned` lists the known gaps none of
/// them reaches.
///
/// Stated limits. It cannot see an edit of `config` written inline,
/// an action named outside `actWords`, or a method handed over
/// without a call. `set…`, `save…` and `write…` are left out, since
/// most are ordinary setting writes, and a row `plainRow` skips is
/// taken to have a setter: all were compared with the verbs by name
/// on 2026-12-27, and those without one are in `unscanned`. A gap
/// goes red only when its verb ships under the planned name. That a
/// verb does what its button does is the verb's own suite's: some
/// setters write only the value profiles share, where the switch
/// writes the one in effect. The KiwiHub panel's and the bars' own
/// menus are outside the rule's scope.
@Suite("Every GUI action has a verb", .tags(.census))
struct ActionVerbParityTests {
    private static let app = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk")

    /// First words that name an act rather than a setting's write.
    private static let actWords: Set = [
        "add", "adopt", "apply", "choose", "claim", "clear", "copy",
        "delete", "discard", "even", "export", "follow", "forget",
        "import", "keep", "load", "merge", "move", "overwrite",
        "paint", "remove", "rename", "reorder", "report", "reset",
        "restore", "retry", "revert", "split", "step", "take", "turn",
        "use",
    ]

    /// Row ids taken to have a setter, or that only show something.
    private static let plainRow =
        #"^(settings|config|appWide|keybinding|profile)\b"#
        + #"|^\((readonly|rows|state)\)"#

    @Test("Every census row that acts has a route")
    func censusRows() {
        let rows = SettingKey.allCases.filter { key in
            key.placement.area != nil
                && key.id.range(
                    of: Self.plainRow,
                    options: .regularExpression
                ) == nil
        }
        expectSame(
            Set(rows.map(\.id)),
            Set(ActionRoutes.census.keys.map(\.id))
        )
    }

    @Test("Every act Settings calls has a route")
    func settingsCalls() throws {
        let root = Self.app.appendingPathComponent("Settings")
        var found: Set<String> = []
        for file in try SourceScan.censusSources(under: root) {
            found.formUnion(
                SourceScan.allMatches(
                    in: try SourceScan.strippedSource(at: file),
                    pattern: #"\b(?:model|core)\??\.([a-z]\w*)\s*[({]"#
                )
            )
        }
        let acts = found.filter { name in
            Self.actWords.contains(String(name.prefix { $0.isLowercase }))
        }
        expectSame(acts, Set(ActionRoutes.calls.keys))
    }

    @Test("Every status menu row has a route")
    func statusMenu() throws {
        var found: Set<String> = []
        for file in try SourceScan.censusSources(under: Self.app)
        where file.lastPathComponent.hasPrefix("StatusItem") {
            found.formUnion(
                SourceScan.allMatches(
                    in: try SourceScan.strippedSource(at: file),
                    pattern: #"#selector\(\s*(?:\w+\.)*(\w+)"#
                )
            )
        }
        expectSame(found, Set(ActionRoutes.statusMenu.keys))
    }

    @Test("Every route holds")
    func routesHold() {
        for (action, route) in Self.routes {
            let fault = route.fault
            #expect(fault == nil, "\(action): \(fault ?? "")")
        }
    }

    /// `owed` is the one list of missing verbs, so a gap added or
    /// closed is a line in the diff. It only shrinks: a new action
    /// needs its verb or a ruled exemption, never a line there.
    @Test("The gaps and the verbs owed are the same")
    func gapsAreOwed() {
        expectSame(
            Set(Self.routes.compactMap(\.route.owes)),
            Set(ActionRoutes.owed.keys),
            missing: "a gap not in owed",
            stale: "owed, but no gap waits for it"
        )
    }

    private static var routes: [(action: String, route: ActionRoute)] {
        ActionRoutes.census.map { ($0.key.id, $0.value) }
            + ActionRoutes.calls.map { ($0.key, $0.value) }
            + ActionRoutes.statusMenu.map { ($0.key, $0.value) }
            + ActionRoutes.unscanned.map { ($0.key, $0.value) }
    }

    private func expectSame(
        _ found: Set<String>,
        _ listed: Set<String>,
        missing: String = "no route",
        stale: String = "routed, but gone"
    ) {
        let new = found.subtracting(listed).sorted()
        let old = listed.subtracting(found).sorted()
        #expect(new.isEmpty, "\(missing): \(new)")
        #expect(old.isEmpty, "\(stale): \(old)")
    }
}
