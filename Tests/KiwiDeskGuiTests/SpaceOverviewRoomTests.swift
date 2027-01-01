import AppKit
import Testing

@testable import KiwiDesk

/// Where a Space overview panel's icon and title go (#4528).
@Suite("The room on a Space overview panel (#4528)")
@MainActor
struct SpaceOverviewRoomTests {
    // MARK: the room

    private let whole = CGRect(x: 100, y: 100, width: 200, height: 100)

    @Test("the room is the largest strip beside what stands in front")
    func largestStrip() {
        let room = SpaceOverviewRoom(
            whole: whole,
            within: CGRect(x: 0, y: 0, width: 900, height: 900),
            covers: [CGRect(x: 220, y: 80, width: 300, height: 300)]
        )
        #expect(room.free == CGRect(x: 0, y: 0, width: 120, height: 100))
        #expect(room.size == whole.size)
    }

    @Test("each cover takes from what the last one left")
    func twoCovers() {
        let room = SpaceOverviewRoom(
            whole: whole,
            within: CGRect(x: 0, y: 0, width: 900, height: 900),
            covers: [
                CGRect(x: 220, y: 80, width: 300, height: 300),
                CGRect(x: 100, y: 170, width: 50, height: 30),
                CGRect(x: 600, y: 600, width: 50, height: 30),
            ]
        )
        #expect(room.free == CGRect(x: 0, y: 0, width: 120, height: 70))
    }

    @Test("the room ends where the Space and the screen do")
    func cutAtSpace() {
        let room = SpaceOverviewRoom(
            whole: whole,
            within: CGRect(x: 150, y: 130, width: 50, height: 50),
            covers: []
        )
        #expect(room.free == CGRect(x: 50, y: 30, width: 50, height: 50))
    }

    @Test("the room is in whole points, and a rounding costs none")
    func wholePoints() {
        let screen = CGRect(x: 0, y: 0, width: 900, height: 900)
        func free(_ rect: CGRect) -> CGRect {
            SpaceOverviewRoom(whole: rect, within: screen, covers: []).free
        }
        #expect(
            free(CGRect(x: 0, y: 0, width: 120.6, height: 80.4))
                == CGRect(x: 0, y: 0, width: 120, height: 80)
        )
        #expect(
            free(CGRect(x: 0, y: 0, width: 449.999_999, height: 80))
                == CGRect(x: 0, y: 0, width: 450, height: 80)
        )
    }

    @Test("a covered window has no room left")
    func covered() {
        let room = SpaceOverviewRoom(
            whole: whole,
            within: CGRect(x: 0, y: 0, width: 900, height: 900),
            covers: [whole.insetBy(dx: -1, dy: -1)]
        )
        #expect(room.free.width * room.free.height == 0)
    }

    // MARK: the place

    private let block = CGSize(width: 60, height: 40)

    /// The block's place on `whole`, 200 by 100 and all in sight.
    private func spot(
        _ covers: CGRect...,
        within: CGRect = CGRect(x: 0, y: 0, width: 900, height: 900)
    ) -> CGRect? {
        SpaceOverviewRoom(
            whole: whole,
            within: within,
            covers: covers.map {
                $0.offsetBy(dx: whole.minX, dy: whole.minY)
            }
        )
        .origin(of: block, margin: 6)
        .map { CGRect(origin: $0, size: block) }
    }

    @Test("a cover at the edge leaves icon and title in the middle")
    func edgeCover() {
        let middle = CGRect(x: 70, y: 30, width: 60, height: 40)
        #expect(spot() == middle)
        #expect(spot(CGRect(x: -50, y: 0, width: 114, height: 100)) == middle)
        #expect(spot(CGRect(x: 0, y: 76, width: 200, height: 24)) == middle)
        // One point more, and it moves by one.
        #expect(
            spot(CGRect(x: -50, y: 0, width: 115, height: 100))
                == middle.offsetBy(dx: 1, dy: 0)
        )
    }

    @Test("a cover over the middle moves it the shortest way")
    func middleCover() {
        // To the right there is no room for it.
        #expect(
            spot(CGRect(x: 95, y: 0, width: 38, height: 100))?.origin
                == CGPoint(x: 29, y: 30)
        )
        // 36 to the right, 56 to the left; not that part's middle.
        #expect(
            spot(CGRect(x: 80, y: 0, width: 20, height: 100))?.origin
                == CGPoint(x: 106, y: 30)
        )
        #expect(
            spot(CGRect(x: 60, y: 54, width: 80, height: 46))?.origin
                == CGPoint(x: 70, y: 8)
        )
    }

    @Test("it stays in the middle across before it leaves both ways")
    func oneAxisFirst() {
        // Up and left is nearer than left alone, and off both ways.
        #expect(
            spot(
                CGRect(x: 90, y: 60, width: 110, height: 40),
                CGRect(x: 110, y: 0, width: 90, height: 100)
            )?.origin == CGPoint(x: 24, y: 30)
        )
        #expect(
            spot(
                CGRect(x: 80, y: 0, width: 120, height: 100),
                CGRect(x: 0, y: 60, width: 200, height: 40)
            )?.origin == CGPoint(x: 14, y: 14)
        )
    }

    @Test("the Space's and the screen's edge push it in")
    func edges() {
        #expect(
            spot(within: CGRect(x: 0, y: 0, width: 200, height: 900))?.origin
                == CGPoint(x: 34, y: 30)
        )
        #expect(
            spot(within: CGRect(x: 0, y: 0, width: 160, height: 900)) == nil
        )
    }

    /// Two floats at every place, the panel's own form or a smaller.
    @Test("icon and title never lie under a cover")
    func neverUnder() throws {
        let size = CGSize(width: 300, height: 220)
        let all = CGRect(origin: .zero, size: size)
        var seen = Set<Int>()
        for step in 0..<400 {
            let covers = [
                CGRect(
                    x: CGFloat(step % 20) * 17 - 40,
                    y: CGFloat(step / 20) * 13 - 30,
                    width: 130,
                    height: 90
                ),
                CGRect(
                    x: CGFloat(step * 7 % 300) - 20,
                    y: CGFloat(step * 11 % 220) - 20,
                    width: 90,
                    height: 140
                ),
            ]
            let standIn = SpaceOverviewStandIn()
            standIn.draw(
                .init(
                    icon: nil,
                    title: "A document with a long name",
                    ink: .black,
                    room: SpaceOverviewRoom(
                        whole: all,
                        within: all,
                        covers: covers
                    ),
                    scale: 1
                ),
                on: size,
                isLifted: false
            )
            let parts = try #require(standIn.box.sublayers)
                .filter { !$0.isHidden }
            seen.insert(parts.count)
            for part in parts {
                try #require(all.contains(part.frame), "step \(step)")
                for cover in covers {
                    let cut = part.frame.intersection(cover)
                    try #require(
                        cut.isNull || cut.width * cut.height == 0,
                        "step \(step): \(part.frame) under \(cover)"
                    )
                }
            }
        }
        #expect(seen.contains(2))
    }

    /// The icon drawn for a short title on a panel of 300 by 150.
    private func icon(
        _ standIn: SpaceOverviewStandIn,
        _ covers: CGRect...
    ) throws -> CGRect {
        let size = CGSize(width: 300, height: 150)
        let all = CGRect(origin: .zero, size: size)
        standIn.draw(
            .init(
                icon: nil,
                title: "Notes",
                ink: .black,
                room: SpaceOverviewRoom(
                    whole: all,
                    within: all,
                    covers: covers
                ),
                scale: 1
            ),
            on: size,
            isLifted: false
        )
        return try #require(standIn.parts.first)
    }

    @Test("a cover beside icon and title leaves them their size")
    func sizeBesideCover() throws {
        let bare = try icon(SpaceOverviewStandIn())
        #expect(bare.size == CGSize(width: 60, height: 60))
        let low = CGRect(x: 0, y: 126, width: 300, height: 24)
        #expect(try icon(SpaceOverviewStandIn(), low) == bare)
    }

    @Test("they move back as the cover goes")
    func coverGone() throws {
        let standIn = SpaceOverviewStandIn()
        let middle = CGRect(x: 120, y: 0, width: 60, height: 150)
        let beside = try icon(standIn, middle)
        #expect(!beside.intersects(middle))
        #expect(try icon(standIn).midX == 150)
    }

    // MARK: the form

    private func form(
        _ width: CGFloat,
        _ height: CGFloat,
        hasTitle: Bool = true
    ) -> SpaceOverviewStandIn.Form {
        .init(CGSize(width: width, height: height), hasTitle: hasTitle)
    }

    @Test("the title gives way in steps as the room shrinks")
    func forms() {
        #expect(form(400, 300).lines == 2)
        #expect(form(400, 300).icon == 64)
        #expect(form(400, 300).width == 240)
        #expect(form(200, 88).lines == 2)
        #expect(form(200, 87).lines == 1)
        #expect(form(200, 60).lines == 1)
        #expect(!form(200, 60).isRow)
        #expect(form(200, 59).isRow)
        #expect(form(200, 16).isRow)
        #expect(form(95, 300).lines == 0)
        #expect(form(95, 300).icon == 38)
        #expect(form(98, 40).lines == 0)
        #expect(form(19, 300).icon == 0)
        #expect(form(300, 15).icon == 0)
        #expect(form(400, 300, hasTitle: false).lines == 0)
    }

    @Test(
        "icon and title fit the room they were chosen for",
        arguments: [
            CGSize(width: 96, height: 60), CGSize(width: 96, height: 88),
            CGSize(width: 100, height: 16), CGSize(width: 500, height: 500),
        ]
    )
    func fits(size: CGSize) throws {
        let standIn = SpaceOverviewStandIn()
        let content = SpaceOverviewStandIn.Content(
            icon: nil,
            title: "A long title of a document with more words than fit",
            ink: .black,
            room: SpaceOverviewRoom(size: size),
            scale: 2
        )
        standIn.draw(content, on: size, isLifted: false)
        let room = CGRect(origin: .zero, size: size)
        let parts = try #require(standIn.box.sublayers)
        #expect(parts.count == 2)
        for part in parts {
            #expect(!part.isHidden)
            #expect(part.frame.width > 0)
            #expect(room.contains(part.frame), "\(part.frame) in \(size)")
        }
        #expect(!parts[0].frame.intersects(parts[1].frame))
    }
}
