import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Every action in Settings and the status item's menu names its
/// dispatched verb, its exemption or the issue that owes the verb
/// (#4188; `docs/design-decisions.md` ▸ *What the GUI can do, the
/// CLI can do*). Three rosters, each held to its map both ways: the
/// census, the act-word calls Settings makes on its model and on
/// Core, and the status menu's selectors.
///
/// Stated limits. It cannot see an edit of `config` written inline,
/// an action named outside `actWords`, or a method handed over
/// without a call. `set…`, `save…` and `write…` are left out, since
/// most are ordinary setting writes. That a verb does what its
/// button does is the verb's own suite's, and the KiwiHub panel's
/// and the bars' own menus are outside the rule's scope.
@Suite("Every GUI action has a verb", .tags(.census))
struct ActionVerbParityTests {
    private static let app = SourceScan.repoRoot(from: #filePath)
        .appendingPathComponent("Sources/KiwiDesk")

    /// First words that name an act rather than a setting's write.
    private static let actWords: Set = [
        "add", "apply", "choose", "claim", "clear", "copy", "delete",
        "discard", "even", "export", "follow", "forget", "import",
        "keep", "merge", "move", "remove", "rename", "reorder",
        "report", "reset", "restore", "split", "use",
    ]

    /// Row ids a setter owns, or that offer nothing to press.
    private static let plainRow =
        #"^(settings|config|appWide|keybinding|profile)\b"#
        + #"|^\((readonly|rows|state|link)\)"#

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
        let named =
            ActionRoutes.census.map { ($0.key.id, $0.value) }
            + ActionRoutes.calls.map { ($0.key, $0.value) }
            + ActionRoutes.statusMenu.map { ($0.key, $0.value) }
        for (action, route) in named {
            let fault = route.fault
            #expect(fault == nil, "\(action): \(fault ?? "")")
        }
    }

    /// The known gaps, which only go down: a verb that ships turns
    /// its gap red in `routesHold`. A new action needs its verb or
    /// a ruled exemption, never a higher number here.
    @Test("The known gaps only shrink")
    func gapsOnlyShrink() {
        func gaps(_ routes: some Sequence<ActionRoute>) -> Int {
            routes.filter(\.isGap).count
        }
        #expect(gaps(ActionRoutes.census.values) == 33)
        #expect(gaps(ActionRoutes.calls.values) == 40)
        #expect(gaps(ActionRoutes.statusMenu.values) == 4)
    }

    private func expectSame(_ found: Set<String>, _ routed: Set<String>) {
        let missing = found.subtracting(routed).sorted()
        let stale = routed.subtracting(found).sorted()
        #expect(missing.isEmpty, "no route: \(missing)")
        #expect(stale.isEmpty, "routed, but gone: \(stale)")
    }
}
