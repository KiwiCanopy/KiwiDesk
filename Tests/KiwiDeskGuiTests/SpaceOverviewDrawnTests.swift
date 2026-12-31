import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Where the Space overview's view puts its marks and names (#4528).
@Suite("The drawn Space overview (#4528)")
@MainActor
struct SpaceOverviewDrawnTests {
    private func view(_ rig: SpaceOverviewRig) -> SpaceOverviewView {
        rig.rest()
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(),
            look: SpaceBarLook(),
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.draw()
        return view
    }

    private func rig(_ space: SpaceOverviewRig.Space) -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([[space]])
        rig.open()
        return rig
    }

    @Test(
        "a \"+n\" stays inside its Space",
        arguments: [LayoutMode.monocle, .bsp]
    )
    func countInside(mode: LayoutMode) throws {
        let rig = rig(
            .init(
                id: "1",
                windows: [1],
                isShown: true,
                mode: mode,
                hidden: [2, 3]
            )
        )
        let view = view(rig)
        #expect(view.counts.count == 1)
        let mark = try #require(view.counts.values.first)
        #expect(!mark.isHidden)
        let space = view.column.geometry.rect(0)
        // Half a point: the frame is aligned to the backing.
        #expect(space.insetBy(dx: -0.5, dy: -0.5).contains(mark.frame))
        if mode == .monocle {
            #expect(abs(mark.frame.minY - space.minY) <= 0.5)
        } else {
            #expect(abs(mark.frame.maxX - space.maxX) <= 0.5)
        }
    }

    @Test("Monocle's \"+n\" stays on the shown window beside a full screen")
    func countBesideFullScreen() throws {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1])
        space.isShown = true
        space.mode = .monocle
        space.hidden = [2, 3]
        space.fullScreen = [4]
        let view = view(rig(space))
        let mark = try #require(view.counts.values.first)
        let area = view.column.geometry.rect(0)
        #expect(abs(mark.frame.midX - area.midX) <= 1)
    }

    @Test("Monocle's \"+n\" stays on its window under a float")
    func countUnderFloat() throws {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1])
        space.isShown = true
        space.mode = .monocle
        space.hidden = [2, 3]
        space.floats = [4]
        let view = view(rig(space))
        let mark = try #require(view.counts.values.first)
        let area = view.column.geometry.rect(0)
        #expect(abs(mark.frame.midX - area.midX) <= 1)
    }

    @Test("a \"+n\" keeps to its window where the row is scrolled")
    func countPanned() throws {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1])
        space.isShown = true
        space.hidden = [2]
        let view = view(rig(space))
        let mark = try #require(view.counts.values.first)
        let before = mark.frame.minX
        view.column.spaces[0].pan.x = 100
        view.draw()
        let moved = 100 * view.column.geometry.drawnScale
        #expect(abs(before - moved - mark.frame.minX) <= 1)
    }

    @Test("a full-screen window does not sharpen its Space's corners")
    func plateRadiusBesideFullScreen() {
        var space = SpaceOverviewRig.Space(id: "1", windows: [])
        space.fullScreen = [4]
        let view = view(rig(space))
        let radius = view.plateRadius(
            view.column.spaces[0],
            view.column.geometry
        )
        #expect(radius == 14)
    }

    @Test("a Space is as round as the windows flush with its edge")
    func plateRadius() {
        let view = view(rig(.init(id: "1", windows: [1], isShown: true)))
        let geometry = view.column.geometry
        let flush = view.plateRadius(view.column.spaces[0], geometry)
        #expect(flush == view.radius(geometry))
        #expect(flush < 14)
        let empty = self.view(rig(.init(id: "2", windows: [])))
        #expect(
            empty.plateRadius(empty.column.spaces[0], geometry) == 14
        )
    }

    @Test("search leaves the name of a Space without a match readable")
    func leftOutName() throws {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ]
        ])
        rig.open()
        rig.model.search("Window 1")
        let view = view(rig)
        #expect(view.isLeftOut(view.column.spaces[1]))
        #expect(try #require(view.names["2"]).alphaValue == 1)
    }

    @Test("a name held at the top stays below the menu bar")
    func nameBelowMenuBar() throws {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ]
        ])
        rig.menuBar = 40
        rig.open()
        rig.model.press(.step(.down))
        let view = view(rig)
        #expect(view.column.geometry.rect(0).minY < 0)
        let name = try #require(view.names["1"])
        #expect(!name.isHidden)
        #expect(abs(name.frame.minY - 50) <= 0.5)
    }

    @Test("the line at the bottom covers the window behind it")
    func lineCovers() {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ]
        ])
        rig.open()
        let view = view(rig)
        let line = view.line.frame
        let middle = CGPoint(x: line.midX, y: line.midY)
        #expect(!view.line.isHidden)
        #expect(view.column.hit(middle)?.window == WindowID(2))
        #expect(view.hit(middle) == nil)
        let beside = CGPoint(x: line.minX - 5, y: line.midY)
        #expect(view.hit(beside)?.window == WindowID(2))
    }

    @Test("held lineup keys keep the verb on Return")
    func lineupLine() {
        let rig = rig(.init(id: "1", windows: [1], isShown: true))
        rig.lineups = [.init(name: "Work", spaces: ["1"])]
        rig.moveLineups = ["1": "Work"]
        rig.model.reload()
        rig.model.noteModifiers([.control, .command])
        let parts = SpaceOverviewLine.parts(rig.model)
        #expect(rig.model.showsLineups)
        #expect(
            parts.starts(with: [
                .text("↩"), .text(SpaceOverviewText.jumpShowing("Work")),
            ])
        )
    }
}
