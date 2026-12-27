import Foundation
import Testing

@testable import KiwiDeskCore

/// A key sequence as a row of the shortcut table (#3124): its action
/// is its leader, its value the whole tree, written back whole since a
/// profile holds or overrides a sequence whole (#1871).
@Suite("Key sequences in the row table (#3124)")
struct KeyRowSequenceTests {
    private typealias Table = RuleReachTable<String>
    private let left = "KiwiDesk.focus(\"left\")"
    private let leader = "ctrl+alt+space"

    private func tree(_ label: String = "Leader") -> KeyBinding {
        .sequence(
            combo: leader,
            label: label,
            steps: [KeyBinding(combo: "h", lua: left, kind: .navigation)]
        )
    }

    private func layers(_ rows: [KeyBinding]) -> [KeyLayer] {
        [KeyLayer(name: KeyLayer.defaultName, bindings: rows)]
    }

    private func desk(
        _ base: [KeyBinding],
        home: [KeyBinding]? = nil
    ) -> KeyDesk {
        KeyDesk(
            base: layers(base),
            overrides: [
                ("Work", nil),
                ("Home", home.map { KeyLayerOverride(layers: layers($0)) }),
            ]
        )
    }

    private func sequences(_ desk: KeyDesk, _ name: String?) -> [KeyBinding] {
        desk.layers(name).flatMap(\.sequences)
    }

    @Test("a sequence is named by its leader, its tree the value")
    func namedByLeader() throws {
        let row = KeyRow(layer: KeyLayer.defaultName, binding: tree())
        let key = try #require(row.key)
        #expect(
            key == Table.sequenceID(layer: row.layer, leader: leader)
        )
        #expect(Table.leader(of: key) == leader)
        #expect(Table.sequenceTree(row.value) == tree())
        // No row id rides the value, so two copies of a tree agree.
        #expect(Table.value(of: tree()) == Table.value(of: tree()))
        // An unrecorded leader names no key.
        #expect(Table.key(of: .sequence(combo: ""), layer: row.layer) == nil)
    }

    @Test("a profile's own tree is written back whole")
    func ownTreeRoundTrips() throws {
        var desk = desk([tree()], home: [tree("Mine")])
        #expect(sequences(desk, "Home") == [tree("Mine")])
        var page = desk.page("Home")
        let id = try #require(page.layers[0].bindings.first?.id)
        page.edit(id) { $0.label = "Home's" }
        desk.save(page)
        #expect(sequences(desk, "Home") == [tree("Home's")])
        #expect(sequences(desk, nil) == [tree()])
    }

    @Test("writing one sequence leaves the layer's others alone")
    func otherSequencesStay() throws {
        let other = KeyBinding.sequence(combo: "ctrl+alt+b", label: "B")
        var desk = desk([tree(), other])
        var page = desk.page("Work")
        let id = try #require(page.layers[0].bindings.first?.id)
        page.edit(id) { $0.label = "New" }
        desk.save(page)
        #expect(sequences(desk, nil) == [tree("New"), other])
        page = desk.page("Work")
        page.drop(try #require(page.layers[0].bindings.first?.id), .everywhere)
        desk.save(page)
        #expect(sequences(desk, nil) == [other])
        #expect(sequences(desk, "Home") == [other])
    }

    @Test("a stored page's sequence reaches the profile it ticks")
    func storedTick() throws {
        var desk = desk([])
        var page = desk.page("Home", isLoaded: false)
        page.add(tree(), to: KeyLayer.defaultName)
        desk.save(page)
        #expect(sequences(desk, "Home") == [tree()])
        #expect(sequences(desk, "Work").isEmpty)

        page = desk.page("Home", isLoaded: false)
        let row = try #require(page.layers.first?.sequences.first)
        page.picks[row.id] = .listed(["Work", "Home"])
        desk.save(page)
        #expect(sequences(desk, "Work") == [tree()])
        #expect(sequences(desk, "Home") == [tree()])
        #expect(sequences(desk, nil).isEmpty)
    }

    @Test(
        "a profile's own row on the leader keeps it, ticked or not",
        arguments: [
            nil, RuleReach.shared(joining: ["Home"]),
            .listed(["Work", "Home"]),
        ]
    )
    func ownRowOnTheLeaderKeeps(_ pick: RuleReach?) {
        var desk = desk([], home: [KeyBinding(combo: leader, lua: left)])
        var page = desk.page("Work")
        let added = tree()
        page.add(added, to: KeyLayer.defaultName)
        page.picks[added.id] = pick
        let snapshot = desk.save(page)
        #expect(desk.runs("Home") == ["\(leader) \(left)"])
        #expect(sequences(desk, "Work") == [tree()])

        let index = KeyRowIndex(snapshot.keyLayers)
        let row = KeyRow(layer: KeyLayer.defaultName, binding: added)
        let mine = KeyRow(
            layer: KeyLayer.defaultName,
            binding: KeyBinding(combo: leader, lua: left)
        )
        #expect(index.rival(of: row, for: "Home")?.binding.lua == left)
        // The other way round: a row asks a profile holding the tree.
        #expect(index.rival(of: mine, for: "Work")?.binding == tree())
        #expect(index.rival(of: mine, for: "Home") == nil)
    }
}
