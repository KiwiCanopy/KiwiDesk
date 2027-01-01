import Foundation
import Testing

@testable import KiwiDeskCore

/// The exported log's header (#3214) reads the keep document, so
/// a root added there joins the header or is left out by name. A
/// root in no set would be a live value a report never
/// shows.
@Suite("Problem report roots (#3214)")
@MainActor
struct ProblemReportRootsTests {
    @Test("every keep root is in the header or left out by name")
    func everyRootIsRuled() throws {
        let core = makeTestCore()
        guard case .object(let document) = core.keepDocument else {
            Issue.record("the keep document is no object")
            return
        }
        let roots = Set(document.keys)
        #expect(roots.count >= 7)
        let below =
            KiwiCore.headerCounted + KiwiCore.headerLeftOut
            + [KeepArrangement.fallbackSpace]
        let counted = Set(below.compactMap(\.first))
        let ruled = Set(KiwiCore.headerDefaults.keys)
            .union(counted)
            .union([KiwiCore.headerListed])
        #expect(roots == ruled)
        // The arrangement is ruled member by member.
        let arrangement = KeepArrangement(
            fallback: "1",
            lineups: [],
            pins: [:],
            order: ScreenOrder([])
        )
        #expect(
            Set((arrangement.json.objectValue ?? [:]).keys)
                == Set(
                    below.filter { $0.first == KeepRoot.arrangement }
                        .compactMap { $0.dropFirst().first }
                )
        )
        #expect(
            Set(KiwiCore.headerDefaults.keys)
                .isDisjoint(with: counted)
        )
    }

    @Test("a live value off its default reaches the header")
    func liveValuesReachTheHeader() throws {
        let core = makeTestCore()
        let before = core.changedSettingsLines
        #expect(!before.contains { $0.hasPrefix("/focus_wrap") })
        let wrap = try #require(
            FocusWrap.allCases.first { $0 != FocusWrap.defaultMode }
        )
        #expect(!before.contains { $0.hasPrefix("/space_modes") })
        core.focusWrap.base = wrap
        #expect(
            core.changedSettingsLines.contains(
                "/focus_wrap = \"\(wrap.rawValue)\""
            )
        )
    }

    /// `shared` is one root to the test above, so each value in it is
    /// asked for here (#4561).
    @Test("a shared value is in effect somewhere, or in the header")
    func sharedValuesReachTheHeader() throws {
        let core = makeTestCore()
        let call = core.execute(
            "scroll_gesture.set_step_length",
            args: [.number(14)]
        )
        #expect(call.isSuccess)
        let document = core.keepDocument
        let lines = core.changedSettingsLines
        #expect(lines.contains("/scroll_gesture/step_length = 14"))
        let shared = KeepFamily.diff(.object([:]), document)
            .filter { $0.first == KeepRoot.shared }
            .map { Array($0.dropFirst()) }
        #expect(shared.count >= 5)
        for path in shared
        where KeepPointer.value(at: path, in: document) == nil {
            let name = KeepPointer.string(path)
            #expect(lines.contains { $0.hasPrefix("\(name) = ") }, "\(name)")
        }
    }

    @Test("a shared value the profile hides stays out of the header")
    func hiddenSharedValuesStayOut() throws {
        let hidden = JSONValue.object([
            KeepRoot.focusWrap: .string("own"),
            KeepRoot.shared: .object([
                KeepRoot.focusWrap: .string("shared"),
                KeepRoot.floatRules: .object(["com.example": .bool(true)]),
            ]),
        ])
        #expect(KiwiCore.withSharedAlone(hidden) == hidden)
    }

    /// An app and a window title are the user's own, and a log may
    /// land in public (#4526).
    @Test("a KiwiHub window rule reaches the header as a count")
    func windowRulesStayOut() {
        let core = makeTestCore()
        core.setAppWide(persisting: false) {
            $0.kiwiHubWindowRules.set(.search, at: "com.secret:Salary")
            $0.kiwiHubWindowRules.setExtra(.list)
            $0.kiwiHubSpaceParts.set([])
        }
        let header = core.logExportHeader
        #expect(!header.contains("com.secret"))
        #expect(!header.contains("Salary"))
        let group = "/app_wide/kiwihub"
        #expect(header.contains("\(group)/window_rule = 1 entry\n"))
        // The group's other values stay in it.
        #expect(header.contains("\(group)/space_parts = []"))
        #expect(header.contains("\(group)/extra_window_rule = \"list\""))
    }
}
