import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// When the pictures of a Space's bars are drawn, and when again.
extension SpaceOverviewShelvesTests {
    /// Half a Space's bars would read as its bars.
    @Test("one bar a turn, and the old ones stand until all are drawn")
    func wholeSets() throws {
        let rig = SpaceOverviewRig([
            [.init(id: "1", windows: [1], isShown: true)]
        ])
        rig.shelves["1"] = Self.both(1)
        rig.open()
        let space = rig.model.columns[0].spaces[0]
        #expect(rig.model.readShelf())
        #expect(rig.barAsks == 1)
        #expect(space.bars.pictures.isEmpty)
        #expect(space.bars.shelf == nil)
        #expect(!rig.model.readShelf())
        #expect(rig.barAsks == 2)
        let old = space.bars.pictures
        #expect(old.count == 2)
        rig.shelves["1"] = Self.both(2)
        rig.model.reload()
        #expect(rig.model.readShelf())
        #expect(space.bars.pictures == old)
        #expect(!rig.model.readShelf())
        #expect(space.bars.pictures.count == 2)
        #expect(space.bars.pictures != old)
        // Nothing new: both are taken over in one turn, as they are.
        let images = space.bars.pictures.map(\.image)
        rig.model.reload()
        #expect(!rig.model.readShelf())
        let next = space.bars.pictures.map(\.image)
        #expect(next.count == 2)
        #expect(zip(next, images).allSatisfy { $0 === $1 })
    }

    @Test("another appearance draws them again")
    func appearance() throws {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        let view = view(rig)
        let space = rig.model.columns[0].spaces[0]
        let old = space.bars.pictures
        rig.appearance = try #require(NSAppearance(named: .darkAqua))
        view.viewDidChangeEffectiveAppearance()
        #expect(space.bars.isOwed)
        while rig.model.readShelf() {}
        #expect(space.bars.pictures.count == 1)
        #expect(space.bars.pictures != old)
    }

    /// A title that keeps changing reads the desk 5 times a second.
    @Test("a read between two bars keeps those drawn already")
    func readBetween() {
        let rig = SpaceOverviewRig([
            [.init(id: "1", windows: [1], isShown: true)]
        ])
        rig.shelves["1"] = Self.both(1)
        rig.open()
        rig.model.readShelf()
        let space = rig.model.columns[0].spaces[0]
        #expect(space.bars.pictures.isEmpty)
        rig.model.reload()
        #expect(!rig.model.readShelf())
        #expect(space.bars.pictures.count == 2)
    }

    @Test("a title may be written as soon as the first bar is drawn")
    func titleBetween() {
        let rig = SpaceOverviewRig([
            [.init(id: "1", windows: [1], isShown: true)]
        ])
        rig.shelves["1"] = Self.both(1)
        rig.open()
        #expect(!rig.model.columns[0].writesTitles)
        rig.model.readShelf()
        #expect(rig.model.columns[0].spaces[0].bars.shelf == nil)
        #expect(rig.model.columns[0].writesTitles)
    }

    @Test("a Space that never had its bars goes before a nearer one")
    func missingFirst() {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ]
        ])
        for id in [SpaceID("1"), "2"] {
            rig.shelves[id] = Self.shelf(id, window: 1)
        }
        rig.open()
        rig.model.readShelf()
        rig.model.reload()
        rig.model.readShelf()
        #expect(rig.shelfReads == ["1", "2"])
    }

    @Test("a display setting of macOS draws them again")
    func displaySettings() {
        let rig = rig([.init(id: "1", windows: [1], isShown: true)])
        let view = view(rig)
        let window = NSWindow(
            contentRect: view.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = view
        while rig.model.readShelf() {}
        let space = rig.model.columns[0].spaces[0]
        #expect(!space.bars.isOwed)
        NSWorkspace.shared.notificationCenter.post(
            name: NSWorkspace
                .accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
        #expect(space.bars.isOwed)
    }
}
