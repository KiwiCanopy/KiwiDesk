import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A look rename or delete that did nothing says why, on the Looks
/// shelf and on Simple's Look card, and the rename popover stays open
/// (#4403).
@Suite("Look shelf failures (#4403)")
@MainActor
struct LookShelfFailureTests {
    /// A model whose library holds "Mine"; `refusing`, written by a
    /// newer build, so every write to it is refused.
    private func model(refusing: Bool) throws -> SettingsModel {
        let model = makeTestModel()
        try model.core.saveLook(named: "Mine", from: model.config.settings)
        model.refreshLooks()
        guard refusing else { return model }
        let url = model.core.lookLibrary.url
        var root = try #require(
            try JSONSerialization.jsonObject(
                with: Data(contentsOf: url)
            ) as? [String: Any]
        )
        root["format"] = LookDocument.currentFormat + 1
        try JSONSerialization.data(withJSONObject: root).write(to: url)
        return model
    }

    @Test("a refused rename or delete answers why")
    func refusedWrites() throws {
        let model = try model(refusing: true)
        let said = LookFailures.library
        #expect(model.renameUserLook(from: "Mine", to: "New") == said)
        // The tile the open popover stands on is still there.
        #expect(model.userLooks.map(\.name) == ["Mine"])
        #expect(model.deleteUserLook("Mine") == said)
    }

    @Test("a rename or delete that went through answers nothing")
    func allowedWrites() throws {
        let model = try model(refusing: false)
        #expect(model.renameUserLook(from: "Mine", to: "New") == nil)
        #expect(model.userLooks.map(\.name) == ["New"])
        #expect(model.deleteUserLook("New") == nil)
        #expect(model.userLooks.isEmpty)
    }

    private func flat(_ file: String) throws -> String {
        try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Components/" + file
                )
        ).filter { !$0.isWhitespace }
    }

    private static let spoken =
        "failure=reasonguardletreasonelse{return}"
        + "AccessibilityNotification.Announcement(reason).post()"

    /// A view outside a window drops `@State` writes, so the views'
    /// half is read from source, as `PaletteShelfFailureTests` does.
    @Test("the Looks shelf keeps, speaks and draws the answer")
    func shelfKeepsTheAnswer() throws {
        let actions = try flat("Looks/LooksShelf+Actions.swift")
        for needle in [
            Self.spoken,
            "note(model.renameUserLook(from:oldName,to:typed))"
                + "guardfailure==nilelse{return}renameRequest=nil",
            "note(model.deleteUserLook(name))reload()"
                + "guardfailure==nilelse{return}returningTile=neighbour",
        ] {
            #expect(actions.contains(needle), "\(needle)")
        }
        // Every reason goes through `note`, which speaks it.
        #expect(
            actions.replacingOccurrences(of: "failure==", with: "")
                .occurrences(of: "failure=") == 1
        )
        let shelf = try flat("Looks/LooksShelf.swift")
        for needle in [
            "ifletfailure,saveRequest==nil,renameRequest==nil"
                + "{Text(failure)",
            "failure=nilsaveRequest=NameEditRequest(",
            "failure=nilrenameRequest=NameEditRequest(",
        ] {
            #expect(shelf.contains(needle), "\(needle)")
        }
        #expect(
            try flat("Looks/LooksShelf+Copy.swift")
                .contains("failure=nilrenameRequest=request")
        )
        let share = try flat("Looks/LooksShelf+Share.swift")
        #expect(share.contains("failure=nilshareRequest=NameEditRequest("))
        #expect(share.occurrences(of: "failure=") == 1)
        #expect(
            try flat("Looks/LooksShelf+Popovers.swift")
                .occurrences(of: "problem:{_infailure}") == 2
        )
    }

    @Test("Simple's Look card keeps, speaks and draws the answer")
    func simpleKeepsTheAnswer() throws {
        let card = try flat("Simple/SimpleLookCard.swift")
        for needle in [
            Self.spoken,
            "ifletfailure,renameRequest==nil{Text(failure)",
            "failure=nilrenameRequest=NameEditRequest(",
            "note(model.renameUserLook(from:old,to:name))"
                + "iffailure==nil{renameRequest=nil}",
            "note(model.deleteUserLook(look.name))"
                + "guardfailure==nilelse{return}focusedTile=neighbour",
        ] {
            #expect(card.contains(needle), "\(needle)")
        }
    }
}
