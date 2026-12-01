import Foundation
import Testing

@testable import KiwiDeskCore

/// A Desktop binding entry's scope (#1609) and count (#3644): an
/// entry is a (profile, count, screen setup) triple, entries of one
/// count and scope replace each other, the gate's rank holds the
/// connected count and puts one scoped to the connected setup
/// first, and a bare name on disk is an unpinned entry for all
/// screen setups.
@Suite("Desktop binding scope: the record (#1609)")
struct DesktopBindingScopeModelTests {
    private let vision = ["Sidecar:3360x1440"]
    private let wide = ["Sidecar:5120x1440"]
    private func record() -> DesktopBinding {
        DesktopBinding(profiles: [], desktop: 1)
    }

    @Test("same count and scope replaces; another scope adds")
    func overlapReplaces() {
        var record = record()
        record.bind(.init(name: "Starter", count: 1))
        record.bind(.init(name: "Vision", setup: vision))
        record.bind(.init(name: "Vision", setup: wide))
        #expect(
            record.entries == [
                .init(name: "Starter", count: 1),
                .init(name: "Vision", setup: vision),
                .init(name: "Vision", setup: wide),
            ]
        )
        // Same count, all setups: replaces Starter only.
        record.bind(.init(name: "Solo", count: 1))
        // Same count, same setup: replaces that one entry only.
        record.bind(.init(name: "Starter", setup: wide))
        #expect(
            record.entries == [
                .init(name: "Vision", setup: vision),
                .init(name: "Solo", count: 1),
                .init(name: "Starter", setup: wide),
            ]
        )
        // Another count never overlaps.
        record.bind(.init(name: "Dual", count: 2))
        #expect(record.entries.count == 4)
    }

    @Test("an unbind of one scope leaves the others")
    func unbindIsScoped() {
        var record = record()
        record.bind(.init(name: "Starter", count: 1))
        record.bind(.init(name: "Vision", setup: vision))
        let scopedEmptied = record.unbind(count: 1, setup: vision)
        #expect(!scopedEmptied)
        #expect(record.entries == [.init(name: "Starter", count: 1)])
        record.bind(.init(name: "Vision", setup: vision))
        let allEmptied = record.unbind(count: 1)
        #expect(!allEmptied)
        #expect(
            record.entries == [.init(name: "Vision", setup: vision)]
        )
        let emptied = record.unbind(.pending("Vision"))
        #expect(emptied)
    }

    @Test("a rename keeps each entry's scope")
    func renameKeepsScope() {
        var record = record()
        record.bind(.init(name: "Vision", setup: vision))
        record.bind(.init(name: "Vision", count: 1))
        record.relabel(nil, from: "Vision", to: "AVP")
        #expect(
            record.entries == [
                .init(name: "AVP", setup: vision),
                .init(name: "AVP", count: 1),
            ]
        )
        #expect(record.names == ["AVP"])
    }

    @Test("the rank: this setup's entries, then all setups'")
    func rankedTiers() {
        var record = record()
        record.bind(.init(name: "Starter", count: 1))
        record.bind(.init(name: "Dual", count: 2))
        record.bind(.init(name: "Vision", setup: vision))
        record.bind(.init(name: "Solo", setup: wide))
        #expect(
            record.ranked(for: vision, preferring: nil).map(\.name)
                == ["Vision", "Starter"]
        )
        // Another count's entry never ranks, live or not (#3644).
        #expect(
            record.ranked(
                for: vision,
                preferring: (ProfileID.legacy(name: "Dual"), "Dual")
            )
            .map(\.name) == ["Vision", "Starter"]
        )
        #expect(
            record.ranked(for: ["Other:1x1"], preferring: nil)
                .map(\.name) == ["Starter"]
        )
    }

    @Test("a bare name is all setups on disk; a scope is an object")
    func storedShape() throws {
        var record = record()
        record.bind(.init(name: "Starter", count: 1))
        record.bind(.init(name: "Vision", setup: ["B:1x1", "A:1x1"]))
        let data = try JSONEncoder().encode(record)
        let object = try #require(
            try JSONSerialization.jsonObject(with: data)
                as? [String: Any]
        )
        let entries = try #require(object["profiles"] as? [Any])
        let pinned = try #require(entries.first as? [String: Any])
        #expect(pinned["profile"] as? String == "Starter")
        #expect(pinned["screen_count"] as? Int == 1)
        #expect(scopedCountIsUnstored(entries))
        let scoped = try #require(entries.last as? [String: Any])
        #expect(scoped["profile"] as? String == "Vision")
        #expect(scoped["setup"] as? [String] == ["A:1x1", "B:1x1"])
        #expect(
            try JSONDecoder().decode(DesktopBinding.self, from: data)
                == record
        )
        // What every record written before #1609 looks like.
        let legacy = Data(#"{"profiles":["Work"],"desktop":2}"#.utf8)
        #expect(
            try JSONDecoder().decode(DesktopBinding.self, from: legacy)
                .entries == [.init(name: "Work")]
        )
    }

    /// A scoped entry's count is its setup's length, never stored.
    private func scopedCountIsUnstored(_ entries: [Any]) -> Bool {
        let scoped = entries.last as? [String: Any]
        return scoped?["screen_count"] == nil
    }

    @Test("a count beside a scope, or below one, is refused")
    func storedCountRefused() {
        for json in [
            #"{"profiles":[{"profile":"V","setup":["A:1x1"],"#
                + #""screen_count":1}],"desktop":1}"#,
            #"{"profiles":[{"profile":"V","screen_count":0}],"#
                + #""desktop":1}"#,
        ] {
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode(
                    DesktopBinding.self,
                    from: Data(json.utf8)
                )
            }
        }
    }

    @Test("a scoped entry naming no screens is refused")
    func emptyScopeRefused() {
        let data = Data(
            #"{"profiles":[{"profile":"V","setup":[]}],"desktop":1}"#.utf8
        )
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(DesktopBinding.self, from: data)
        }
    }
}
