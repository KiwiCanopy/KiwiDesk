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
