import Foundation
import Testing

@testable import KiwiDeskCore

/// The exported log's header names no app, window title or other
/// text of the user's own, since a log may land in public. What it
/// withholds it counts, a setting added later included.
@Suite("Log header privacy (#4538)")
@MainActor
struct LogHeaderPrivacyTests {
    private static let marker = "Tax return"

    private func lines(
        _ live: JSONValue?,
        schema: JSONValue?,
        base: JSONValue? = nil,
        spaces: [SpaceID] = []
    ) -> [String] {
        ChangedSettings(spaces: SpaceLabels(spaces))
            .lines(root: "r", base: base, live: live, schema: schema)
    }

    // MARK: The rule

    /// `value` with every string replaced, and a key and an element
    /// added wherever one fits, each holding the marker.
    private func planted(_ value: JSONValue, extra: JSONValue) -> JSONValue {
        let text = JSONValue.string(Self.marker)
        switch value {
        case .string:
            return text
        case .array(let list):
            return .array(list.map { planted($0, extra: extra) } + [text])
        case .object(let map):
            var out = map.mapValues { planted($0, extra: extra) }
            out[Self.marker] = extra
            return .object(out)
        default:
            return value
        }
    }

    @Test("text planted anywhere in a root never prints")
    func plantedTextNeverPrints() throws {
        let extras: [JSONValue] = [
            .bool(true), .string(Self.marker),
            .object([Self.marker: .string(Self.marker)]),
        ]
        var checked = 0
        for (root, schema) in KiwiCore.headerSchemas {
            for extra in extras {
                let out = ChangedSettings(spaces: SpaceLabels([])).lines(
                    root: root,
                    base: KiwiCore.headerDefaults[root],
                    live: planted(schema, extra: extra),
                    schema: schema
                )
                checked += out.count
                let leaks = out.filter { $0.contains(Self.marker) }
                #expect(leaks.isEmpty, "\(leaks)")
            }
        }
        #expect(checked > 100)
    }

    @Test("a setting the schema does not declare is a count")
    func unknownKeyIsCounted() {
        let schema: JSONValue = .object(["known": .bool(true)])
        for value: JSONValue in [
            .bool(true), .string("x"), .object(["a": .number(1)]),
        ] {
            #expect(
                lines(.object(["later": value]), schema: schema)
                    == ["/r = 1 entry not shown"]
            )
        }
        #expect(lines(.string("x"), schema: nil) == ["/r = text, not shown"])
    }

    /// An app may be named as one of KiwiDesk's own words is spelled.
    @Test("what a string may show is asked of its place")
    func placeDecides() {
        let word = JSONValue.string("stack")
        #expect(
            lines(word, schema: .string("grid")) == ["/r = \"stack\""]
        )
        #expect(
            lines(word, schema: .string(ChangedSettings.userText))
                == ["/r = text, not shown"]
        )
        #expect(lines(word, schema: .string("")) == ["/r = text, not shown"])
        #expect(
            lines(.array([word]), schema: .array([])) == ["/r = 1 entry"]
        )
        #expect(
            lines(.array([word]), schema: .array([.string("bsp")]))
                == ["/r = [\"stack\"]"]
        )
    }

    @Test("a length prints in points and as a share")
    func lengths() {
        let points: JSONValue = .object(["points": .number(900)])
        #expect(
            lines(.number(0.5), schema: points, base: points) == ["/r = 0.5"]
        )
        #expect(
            lines(points, schema: .number(1), base: .number(1))
                == ["/r = {\"points\":900}"]
        )
        #expect(
            lines(.object(["Tax return": .number(1)]), schema: .number(1))
                == ["/r = not shown"]
        )
    }

    // MARK: Spaces

    @Test("a named Space takes one label, a number stays")
    func spaceLabels() {
        let labels = SpaceLabels(["mail", "2", "named Space 1"])
        #expect(labels["2"] == "2")
        #expect(labels["9"] == "9")
        #expect(labels["mail"] == "named Space 1")
        #expect(labels["named Space 1"] == "named Space 2")
        #expect(labels["gone"] == nil)
        let map: JSONValue = .object([
            "mail": .number(1), "2": .number(2), "gone": .number(3),
            "2/1": .number(4),
        ])
        #expect(
            lines(
                map,
                schema: .object([ChangedSettings.anyKey: .number(0)]),
                spaces: ["mail"]
            ) == [
                "/r/2 = 2", "/r/2~11 = 4", "/r/named Space 1 = 1",
                "/r = 1 entry not shown",
            ]
        )
    }

    // MARK: A live header

    @Test("KiwiVision's apps and lenses never print their names")
    func visionNamesStayOut() {
        let core = makeTestCore()
        var lens = VisionLens(name: Self.marker)
        lens.apps = ["com.example.ledger"]
        lens.titles = ["com.example.ledger": ["Payslip"]]
        lens.reminder = "Back to work"
        core.setAppWide(persisting: false) {
            $0.visionNeverDimmed = ["com.example.notes", "stack"]
            $0.visionLenses = [lens]
        }
        let header = core.logExportHeader
        for text in [
            "com.example.notes", "com.example.ledger", Self.marker,
            "Payslip", "Back to work", "\"stack\"",
        ] {
            #expect(!header.contains(text), "\(text)")
        }
        let group = "/app_wide/kiwivision"
        #expect(header.contains("\(group)/never_dimmed = 2 entries"))
        #expect(header.contains("\(group)/lenses = 1 entry"))
    }

    @Test("rules, Spaces and their settings print no name")
    func liveHeaderNamesNothing() throws {
        let core = makeTestCore()
        core.state.workspaces.ensureSpace("client")
        let calls: [(String, [JSONValue])] = [
            (
                "app_rule.set_space",
                [.string("com.example.ledger"), .string("client")]
            ),
            ("app_rule.set_float", [.string("com.example.notes")]),
            ("set_gap_override", [.string("client"), .number(33)]),
        ]
        for (verb, args) in calls {
            let done = core.execute(verb, args: args)
            #expect(done.isSuccess, "\(verb)")
        }
        let header = core.logExportHeader
        for text in ["com.example", "client"] {
            #expect(!header.contains(text), "\(text)")
        }
        #expect(header.contains("/app_rules = 1 entry"))
        #expect(header.contains("/float_rules = 1 entry"))
        #expect(header.contains("  named Space 1 = "))
        #expect(header.contains("/gap/override/named Space 1/"))
    }

    // MARK: Usefulness

    /// What a setting command changes prints in full but for these: a
    /// value the schema forgot would only lose its detail, unseen.
    @Test("a setter's value prints in full unless it is text")
    func settersPrintInFull() throws {
        let core = try KeepFixture.core()
        var withheld: Set<String> = []
        var ran = 0
        for verb in APIReference.dispatchable
        where APIReference.kind(ofName: verb) == .setting
            && KeepSetterSamples.unkept[verb] == nil
        {
            for call in KeepSetterSamples.setup[verb] ?? [] {
                _ = core.execute(call.verb, args: call.args)
            }
            for args in KeepSetterSamples.candidates(for: verb, in: core) {
                if core.execute(verb, args: args).isSuccess { ran += 1 }
                for line in core.changedSettingsLines
                where line.hasSuffix("not shown") || line.contains("entr") {
                    withheld.insert(
                        line.components(separatedBy: " = ")[0]
                    )
                }
            }
        }
        #expect(ran > 200)
        #expect(withheld == Self.withheld)
    }

    private static let withheld: Set<String> = [
        "/app_rules", "/float_rules", "/gesture", "/arrangement/lineups",
        "/app_wide/kiwivision/never_dimmed", "/app_wide/kiwivision/lenses",
        "/app_wide/kiwihub/window_rule",
        "/settings/kiwishelf/font_family", "/settings/space/icon/1",
    ]
}
