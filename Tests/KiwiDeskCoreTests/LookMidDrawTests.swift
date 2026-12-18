import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A 6K drawing takes seconds, so the desk moves on under it (#3925).
@Suite("The desk changes while a look's wallpaper is drawn")
@MainActor
struct LookMidDrawTests {
    typealias Fixture = LookDrawingFixture

    @Test("wearing a look without a picture stops the running drawing")
    func barePickStopsTheDrawing() async throws {
        let desk = try await Fixture.worn()
        desk.connect(Fixture.tall)
        var cancelled: Bool?
        desk.midDraw = {
            desk.core.wearLook(desk.bundled("Pill"))
            cancelled = Task.isCancelled
        }
        await desk.report()
        #expect(cancelled == true)
        #expect(desk.sets.isEmpty)
        #expect(desk.saved("Glass 2")?.wallpaper?.names.count == 1)
    }

    @Test("a screen that changed shape while drawn for is drawn again")
    func reshapedWhileDrawn() async throws {
        let desk = try await Fixture.worn()
        let tall = desk.connect(Fixture.tall)
        let square = CGSize(width: 120, height: 120)
        desk.midDraw = {
            desk.core.state.workspaces.upsertDisplay(
                Display(
                    id: tall,
                    name: "S1",
                    frame: CGRect(
                        origin: CGPoint(x: 160, y: 0),
                        size: square
                    )
                )
            )
        }
        await desk.report()
        await desk.drawn()
        #expect(desk.draws.map(\.size) == [Fixture.tall, square])
        #expect(desk.sets == [tall])
    }
}
