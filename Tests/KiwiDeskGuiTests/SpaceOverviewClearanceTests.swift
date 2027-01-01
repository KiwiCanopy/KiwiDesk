import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What a Space overview panel's icon and title keep clear of, still
/// and while something slides (#4528).
@Suite("Clear of what stands before a panel (#4528)")
@MainActor
struct SpaceOverviewClearanceTests {
    private func view(
        _ rig: SpaceOverviewRig
    ) -> SpaceOverviewView {
        rig.rest()
        let view = SpaceOverviewView(
            model: rig.model,
            column: rig.model.columns[0],
            art: SpaceOverviewArt(
                mode: rig.model.lacksPictures ? .panels : .pictures,
                readIcon: { _ in nil }
            ),
            look: SpaceBarLook(),
            ringHex: "#FFFFFF",
            showsLine: true
        )
        view.draw()
        return view
    }

    private func rig(
        _ space: SpaceOverviewRig.Space,
        lacksPictures: Bool = true
    ) -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([[space]], lacksPictures: lacksPictures)
        rig.open()
        return rig
    }

    private func parts(
        _ view: SpaceOverviewView,
        _ id: UInt32
    ) throws -> (icon: CALayer, text: CALayer, art: CALayer) {
        let layer = try #require(view.windowLayers[WindowID(id)])
        let art = try #require(layer.box.sublayers?.first)
        let box = try #require(art.sublayers?.first)
        let both = try #require(box.sublayers)
        return (both[0], both[1], art)
    }

    /// The float covers the panel's middle, where both would stand.
    private func covered(
        hidden: [UInt32] = []
    ) -> (SpaceOverviewRig, SpaceOverviewView) {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1])
        space.isShown = true
        space.floats = [2]
        space.floatFrame = CGRect(x: 300, y: 200, width: 400, height: 400)
        if !hidden.isEmpty {
            space.mode = .monocle
            space.hidden = hidden
            space.floats = []
        }
        let rig = rig(space)
        return (rig, view(rig))
    }

    private func room(
        _ view: SpaceOverviewView,
        _ place: Int = 0
    ) throws -> SpaceOverviewRoom {
        try #require(
            view.room(
                of: place,
                in: view.column.spaces[0],
                0,
                view.column.geometry
            )
        )
    }

    @Test("icon and title keep clear of the window in front")
    func beside() throws {
        let (_, view) = covered()
        let part = try parts(view, 1)
        let own = try #require(view.windowLayers[WindowID(1)]).box.frame
        let float = try #require(view.windowLayers[WindowID(2)]).box.frame
        #expect(float.contains(CGPoint(x: own.midX, y: own.midY)))
        for layer in [part.icon, part.text] {
            #expect(!layer.isHidden)
            let shown = layer.frame.offsetBy(dx: own.minX, dy: own.minY)
            #expect(own.contains(shown))
            #expect(!shown.intersects(float), "\(shown) \(float)")
        }
    }

    /// As a Calculator over the seam of two windows (owner).
    @Test("a float over a window's edge leaves its icon in the middle")
    func edgeFloat() throws {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1])
        space.isShown = true
        space.floats = [2]
        space.floatFrame = CGRect(x: -100, y: 200, width: 300, height: 400)
        let view = view(rig(space))
        #expect(try room(view).free.minX > 0)
        let part = try parts(view, 1)
        for layer in [part.icon, part.text] {
            #expect(abs(layer.frame.midX - part.art.bounds.midX) <= 1)
        }
    }

    @Test("a window in the hand covers nothing")
    func lifted() throws {
        let (rig, view) = covered()
        #expect(try room(view).free.width < room(view).size.width)
        let at = try #require(rig.middle(of: 2))
        #expect(rig.model.pickUp(WindowID(2), at: at))
        view.draw()
        #expect(try room(view).free.size == room(view).size)
    }

    @Test("a count takes its room from the panel under it")
    func count() throws {
        let (_, view) = covered(hidden: [2, 3])
        let count = try #require(
            view.counts.values.first { !$0.isHidden }
        ).frame
        let own = try #require(view.windowLayers[WindowID(1)]).box.frame
        let free = try room(view).free
            .offsetBy(dx: own.minX, dy: own.minY)
        #expect(count.intersects(own), "\(count) \(own)")
        #expect(!free.intersects(count), "\(free) \(count)")
        #expect(free.height > 0)
    }

    // MARK: while something slides

    /// Two Monocle Spaces, each with a count, so its top edge matters.
    @Test("scrolling the stack changes no panel's room")
    func whileScrolling() throws {
        let spaces = ["1", "2"].enumerated().map { index, id in
            var space = SpaceOverviewRig.Space(
                id: SpaceID(id),
                windows: [UInt32(index * 10 + 1)]
            )
            space.isShown = index == 0
            space.mode = .monocle
            space.hidden = [UInt32(index * 10 + 2)]
            return space
        }
        let rig = SpaceOverviewRig([spaces], lacksPictures: true)
        rig.open()
        let view = view(rig)
        let rest = try room(view)
        #expect(rest.free.height < rest.size.height)
        var seen = 0
        for step in 0...400 {
            view.column.offset.jump(to: Double(step) * 0.00237)
            view.draw()
            guard view.column.geometry.rect(0).intersects(view.bounds)
            else { continue }
            seen += 1
            try #require(room(view) == rest, "at step \(step)")
        }
        #expect(seen > 100)
    }

    /// The Spaces grow about the one opened or closed.
    @Test("nothing of a panel moves over as the Spaces grow")
    func whileGrowing() throws {
        let (_, view) = covered(hidden: [2, 3])
        let rest = try room(view)
        let part = try parts(view, 1)
        let places = (part.icon.frame, part.text.frame)
        #expect(rest.free.height < rest.size.height)
        for step in 0...100 {
            view.column.zoom.jump(to: Double(step) / 100)
            view.draw()
            try #require(room(view) == rest, "at step \(step)")
            #expect(part.icon.frame == places.0)
            #expect(part.text.frame == places.1)
        }
        #expect(
            view.column.geometry.drawnScale > view.column.geometry.scale * 1.1
        )
    }

    /// Windows of 400, the last with a count. At half size the screen
    /// shows 2000, from 500 left of the Space, so a fourth sticks out.
    private func row(_ count: UInt32 = 5) -> SpaceOverviewView {
        var space = SpaceOverviewRig.Space(
            id: "1",
            windows: Array(1...count)
        )
        space.isShown = true
        space.width = 400
        space.hidden = [6]
        return view(rig(space))
    }

    /// The third of three has the count, the fourth of five the cut.
    @Test(
        "a sliding row takes its room from where it comes to rest",
        arguments: [(UInt32(3), 2), (UInt32(5), 3)]
    )
    func whileSliding(count: UInt32, place: Int) throws {
        let view = row(count)
        let rest = try room(view, place)
        #expect(rest.free.width > 0)
        #expect(rest.free.width < rest.size.width)
        view.column.spaces[0].pan.x = 133.3
        view.draw()
        #expect(try room(view, place) == rest)
    }

    /// Its window ends where the Space does, so a row on its way from
    /// the left leaves the count a gap it will not have.
    @Test("a count at its Space's edge takes the room it will rest on")
    func countAtTheEdge() throws {
        var space = SpaceOverviewRig.Space(id: "1", windows: [1, 2])
        space.isShown = true
        space.width = 500
        space.hidden = [6]
        let view = view(rig(space))
        let rest = try room(view, 1)
        #expect(rest.free.width > 0)
        #expect(rest.free.width < rest.size.width)
        view.column.spaces[0].pan.x = -133.3
        view.draw()
        #expect(try room(view, 1) == rest)
    }

    @Test("a window sliding out of sight keeps its icon and title")
    func leaving() throws {
        let view = row()
        view.column.spaces[0].pan.x = 333.3
        view.draw()
        let box = try #require(view.windowLayers[WindowID(5)]).box
        #expect(box.frame.intersects(view.bounds))
        let part = try parts(view, 5)
        #expect(!part.icon.isHidden)
        #expect(!part.text.isHidden)
    }

    @Test("a window past the screen's side keeps to what shows of it")
    func pastTheSide() throws {
        let view = row()
        let cut = try room(view, 3)
        #expect(cut.size.width == 200)
        #expect(cut.free.width == 150)
        #expect(try room(view, 0).free.width == 200)
    }
}
