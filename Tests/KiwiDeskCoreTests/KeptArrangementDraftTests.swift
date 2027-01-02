import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A kept arrangement value in a Settings draft that renamed or
/// deleted what it names (#4480).
@Suite("Kept arrangement in a draft (#4480)")
struct KeptArrangementDraftTests {
    private func leaves() throws -> KeptLeaves {
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        let lineup = try #require(
            Lineup(name: "Desk", count: 1, cells: [one: "1"])
        )
        return KeptLeaves(
            fallback: .init("1"),
            lineups: [.init("Desk", lineup)]
        )
    }

    @Test("the draft's names stand")
    func renamed() throws {
        var draft = GuiConfig()
        draft.spaces = ["mail"]
        draft.apply(
            LiveProfileEdit.kept(try leaves()).inNames(
                spaces: ["1": "mail"],
                lineups: ["Desk": "Post"]
            )
        )
        #expect(draft.fallbackSpace == "mail")
        #expect(draft.lineups.map(\.name) == ["Post"])
        #expect(draft.lineups.first?.cells.values.map(\.raw) == ["mail"])
    }

    @Test("a Space the draft deleted stays out")
    func deleted() throws {
        var draft = GuiConfig()
        draft.spaces = ["2"]
        draft.apply(.kept(try leaves()))
        #expect(draft.fallbackSpace == nil)
        #expect(draft.lineups.first?.cells.isEmpty == true)
    }

    @Test("a kept deletion takes the draft's lineup out")
    func deletion() throws {
        var draft = GuiConfig()
        draft.spaces = ["1"]
        draft.apply(.kept(try leaves()))
        try #require(draft.lineups.count == 1)
        draft.apply(.kept(KeptLeaves(lineups: [.init("Desk", nil)])))
        #expect(draft.lineups.isEmpty)
    }

    /// Every leaf that differs from the defaults, as a keep writes it.
    private func kept(
        _ edit: (inout TilingSettings) -> Void
    ) throws -> KeptLeaves {
        var live = TilingSettings()
        edit(&live)
        let json = try #require(live.keepJSON)
        var leaves: [[String]: JSONValue?] = [:]
        for path in KeepPointer.diff(TilingSettings().keepJSON, json) {
            leaves[path] = KeepPointer.value(at: path, in: json)
        }
        return KeptLeaves(settings: leaves, spaceModes: ["5": .monocle])
    }

    /// The Space's own layout values, gaps and icon (#4487).
    @Test("a Space's own values land on the renamed Space")
    func ownValues() throws {
        var stack = StackOverride()
        stack.masterCount = 2
        let leaves = try kept {
            $0.gapsOverride["5"] = .uniform(4)
            $0.spaceIcons["5"] = "globe"
            $0.stack.override["5"] = stack
            $0.maximize.anchorOverride["5"] = .center
        }
        var draft = GuiConfig()
        draft.spaces = ["Five"]
        draft.apply(
            LiveProfileEdit.kept(leaves).inNames(
                spaces: ["5": "Five"],
                lineups: [:]
            )
        )
        #expect(draft.spaceModes == ["Five": .monocle])
        let settings = draft.settings
        #expect(settings.gapsOverride == ["Five": .uniform(4)])
        #expect(settings.spaceIcons == ["Five": "globe"])
        #expect(settings.stack.override["Five"]?.masterCount == 2)
        #expect(settings.stack.override["5"] == nil)
        #expect(settings.maximize.anchorOverride == ["Five": .center])
    }

    @Test("two Spaces that traded names trade their values")
    func swapped() throws {
        let leaves = try kept {
            $0.spaceIcons = ["1": "globe", "5": "star"]
        }
        let named = leaves.inNames(
            spaces: ["1": "5", "5": "1"],
            lineups: [:]
        )
        let settings = named.applied(to: TilingSettings())
        #expect(settings.spaceIcons == ["5": "globe", "1": "star"])
    }

    /// The draft deleted Space Five and gave 5 its name.
    @Test("a Space the draft deleted lends the renamed one nothing")
    func takenName() throws {
        var leaves = try kept {
            $0.spaceIcons = ["5": "globe", "Five": "star"]
        }
        leaves.spaceModes["Five"] = .stack
        let named = leaves.inNames(spaces: ["5": "Five"], lineups: [:])
        #expect(named.settings.count == 1)
        let settings = named.applied(to: TilingSettings())
        #expect(settings.spaceIcons == ["Five": "globe"])
        #expect(named.spaceModes == ["Five": .monocle])
    }

    @Test("nor does a kept lineup or fallback name it")
    func takenNameElsewhere() throws {
        let first = try #require(ScreenSlotKey(count: 2, number: 1))
        let second = try #require(ScreenSlotKey(count: 2, number: 2))
        let lineup = try #require(
            Lineup(
                name: "Desk",
                count: 2,
                cells: [first: "Five", second: "5"]
            )
        )
        let named = KeptLeaves(
            fallback: .init("Five"),
            lineups: [.init("Desk", lineup)]
        ).inNames(spaces: ["5": "Five"], lineups: [:])
        #expect(named.lineups.first?.lineup?.cells == [second: "Five"])
        let fallback = try #require(named.fallback)
        #expect(fallback.space == nil)
    }

    /// A screen's key and a group's are no Space, whatever it is called.
    @Test("a key that is no Space keeps its name")
    func otherKeysStay() throws {
        let leaves = try kept {
            $0.spaceBarStyle.edgeOverride["1/1"] = .top
            $0.gapsOverride["override"] = .uniform(4)
        }
        let named = leaves.inNames(
            spaces: ["1/1": "a", "override": "b", "gap": "c"],
            lineups: [:]
        )
        let settings = named.applied(to: TilingSettings())
        #expect(settings.spaceBarStyle.edgeOverride == ["1/1": .top])
        #expect(settings.gapsOverride == ["b": .uniform(4)])
    }

    @Test("a cleared value is cleared on the renamed Space")
    func cleared() {
        var draft = TilingSettings()
        draft.spaceIcons = ["Five": "globe"]
        let gone: [[String]: JSONValue?] = [["space", "icon", "5"]: .none]
        #expect(gone.count == 1)
        let leaves = KeptLeaves(settings: gone)
        let named = leaves.inNames(spaces: ["5": "Five"], lineups: [:])
        #expect(named.applied(to: draft).spaceIcons.isEmpty)
    }
}
