import Foundation
import Testing

@testable import KiwiDeskCore

/// A key added in the draft that renames its Space (#4441, ▸ Ruling): it
/// is the stored row it repeats, or a further key of that action, and no
/// new row for everyone.
extension KeyRowRenamedTests {
    private static let digit = "ctrl+alt+5"
    private static let other = "ctrl+alt+x"

    private func text(_ space: String, _ chord: String) -> String {
        "\(chord) \(Self.focus(space))"
    }

    /// 5 renamed to Five on Work after `edit`, with a key for it on
    /// `chord` added ahead of the rename or after it.
    private func adding(
        _ chord: String,
        renamedFirst: Bool,
        in desk: inout KeyDesk,
        _ edit: (inout KeyPageDraft) -> Void = { _ in }
    ) {
        func add(_ space: String, _ page: inout KeyPageDraft) {
            page.add(
                KeyBinding(combo: chord, lua: Self.focus(space)),
                to: KeyLayer.defaultName
            )
        }
        rename(["5": "Five"], in: &desk) {
            if renamedFirst { add("Five", &$0) }
        } adding: {
            edit(&$0)
            if !renamedFirst { add("5", &$0) }
        }
    }

    /// An import or a trash took the row, and the key is back.
    @Test(
        "a stored key added again is that key, renamed here",
        arguments: [true, false],
        [RuleRemoval.here, .everywhere]
    )
    func addedAgain(_ renamedFirst: Bool, _ removal: RuleRemoval) {
        var desk = desk()
        adding(Self.digit, renamedFirst: renamedFirst, in: &desk) { page in
            guard let id = page.id(Self.focus("5"), Self.digit) else {
                return
            }
            page.drop(id, removal)
        }
        #expect(desk.runs("Work") == [text("Five", Self.digit)])
        #expect(desk.runs("Home") == [text("5", Self.digit)])
    }

    @Test(
        "a further key on the chord the first one left stays here",
        arguments: [true, false]
    )
    func furtherKey(_ renamedFirst: Bool) {
        var desk = desk()
        adding(Self.digit, renamedFirst: renamedFirst, in: &desk) { page in
            guard let id = page.id(Self.focus("5"), Self.digit) else {
                return
            }
            page.edit(id) { $0.combo = Self.other }
        }
        #expect(
            desk.runs("Work")
                == [text("Five", Self.digit), text("Five", Self.other)]
        )
        #expect(desk.runs("Home") == [text("5", Self.digit)])
    }

    @Test(
        "a key stays here where the page leaves the shared one out",
        arguments: [true, false],
        [["5"], ["1"]] as [Set<SpaceID>]
    )
    func leftOut(_ renamedFirst: Bool, _ home: Set<SpaceID>) {
        var desk = desk(home: home)
        var out = KeyLayerOverride(layers: [])
        out.removed = [KeyLayer.defaultName: [Self.digit]]
        desk.overrides[0].override = out
        adding(Self.other, renamedFirst: renamedFirst, in: &desk)
        #expect(desk.runs("Work") == [text("Five", Self.other)])
        #expect(desk.runs("Home") == [text("5", Self.digit)])
    }

    @Test(
        "a further key of an action only this page has stays here",
        arguments: [true, false]
    )
    func furtherOwnKey(_ renamedFirst: Bool) {
        var desk = desk(home: ["1"], shared: [])
        desk.overrides[0].override = KeyLayerOverride(
            layers: KeyDesk.layers([(Self.digit, Self.focus("5"))])
        )
        adding(Self.other, renamedFirst: renamedFirst, in: &desk)
        #expect(
            desk.runs("Work")
                == [text("Five", Self.digit), text("Five", Self.other)]
        )
        #expect(desk.runs("Home").isEmpty)
    }

    /// Nothing in the files is renamed by it: an edit like any other.
    @Test(
        "the first key of a renamed Space goes to everyone",
        arguments: [true, false]
    )
    func firstKey(_ renamedFirst: Bool) {
        var desk = desk(shared: [(Self.digit, "quit()")])
        adding(Self.other, renamedFirst: renamedFirst, in: &desk)
        for name in ["Work", "Home"] {
            #expect(
                desk.runs(name)
                    == ["\(Self.digit) quit()", text("Five", Self.other)],
                "\(name)"
            )
        }
    }

    /// The page's 6 is the stored 5 by then, and its 5 the stored 6.
    @Test("after a swap a key is told by the name its files have")
    func addedAgainInASwap() {
        for (space, isStored) in [("6", true), ("5", false)] {
            var desk = desk(
                work: ["5", "6"],
                home: ["5", "6"],
                shared: [
                    (Self.digit, Self.focus("5")),
                    ("ctrl+alt+6", Self.focus("6")),
                ]
            )
            rename(["5": "6", "6": "5"], in: &desk) { page in
                guard let id = page.id(Self.focus("6"), Self.digit) else {
                    return
                }
                page.drop(id, .here)
                page.add(
                    KeyBinding(combo: Self.digit, lua: Self.focus(space)),
                    to: KeyLayer.defaultName
                )
            }
            #expect(
                desk.runs("Work")
                    == [
                        text(isStored ? "6" : "5", Self.digit),
                        text("5", "ctrl+alt+6"),
                    ]
            )
            #expect(
                desk.runs("Home")
                    == [text("5", Self.digit), text("6", "ctrl+alt+6")]
            )
        }
    }

    /// Its key went to a second key of its own action.
    @Test(
        "a key given up for a second one is given up here alone",
        arguments: [true, false]
    )
    func releasedKey(_ renamedFirst: Bool) {
        var desk = desk(home: ["1"])
        adding(Self.digit, renamedFirst: renamedFirst, in: &desk) { page in
            guard let id = page.id(Self.focus("5"), Self.digit) else {
                return
            }
            page.edit(id) { $0.combo = Self.other }
            page.released.insert(id)
        }
        #expect(
            desk.runs("Work")
                == [text("Five", Self.digit), text("Five", Self.other)]
        )
        #expect(desk.runs("Home") == [text("Five", Self.digit)])
    }

    /// A Built-in row leaves the page with its key.
    @Test(
        "the next key of a released row is this page's",
        arguments: [true, false]
    )
    func nextKeyOfAReleasedRow(_ renamedFirst: Bool) {
        var desk = desk(home: ["1"])
        adding(Self.other, renamedFirst: renamedFirst, in: &desk) { page in
            guard let id = page.id(Self.focus("5"), Self.digit) else {
                return
            }
            page.drop(id)
            page.released.insert(id)
        }
        #expect(desk.runs("Work") == [text("Five", Self.other)])
        #expect(desk.runs("Home") == [text("5", Self.digit)])
    }
}
