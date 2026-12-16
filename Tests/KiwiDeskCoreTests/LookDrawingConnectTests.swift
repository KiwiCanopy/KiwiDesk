import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A look wearing its own drawn background draws one for a screen
/// that connects later (#3925), on that screen alone and wherever the
/// drawing is stored; a picture the user chose is never drawn over.
@Suite("Look drawing for a screen that connects")
@MainActor
struct LookDrawingConnectTests {
    typealias Fixture = LookDrawingFixture

    /// Glass 2 wearing Glass's drawing on one wide screen, reported.
    private func worn() async throws -> Fixture {
        let desk = Fixture(Fixture.wide)
        await desk.report()
        _ = try await desk.core.copyLookWithOwnWallpaper(desk.glass)
        #expect(desk.sets == [DisplayID(1)])
        desk.sets = []
        desk.draws = []
        return desk
    }

    @Test("a new shape is drawn, stored and set on that screen alone")
    func portraitIsDrawn() async throws {
        let desk = try await worn()
        let hand = URL(fileURLWithPath: "/hand.png")
        desk.shown[DisplayID(1)] = hand
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.map(\.size) == [Fixture.tall])
        #expect(desk.sets == [tall])
        #expect(desk.shown[DisplayID(1)] == hand)
        let held = try #require(desk.saved("Glass 2")?.wallpaper)
        #expect(held.names.count == 2)
        #expect(desk.live == held)
        let name = desk.shown[tall]?.lastPathComponent ?? ""
        #expect(
            desk.core.wallpaperLibrary.pixelSize(of: name) == Fixture.tall
        )
    }

    @Test("the new drawing takes the copy's colours, not the live ones")
    func drawsInTheCopysColours() async throws {
        let desk = try await worn()
        let own = desk.core.tiler.settings.borderStyle.focusedColor
        desk.core.tiler.settings.borderStyle.focusedColor = "#123456"
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.map(\.accent) == [own])
    }

    @Test("a second screen of one shape takes the picture held for it")
    func twinIsNotDrawnAgain() async throws {
        let desk = try await worn()
        let twin = desk.connect(Fixture.wide)
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.sets == [twin])
        #expect(desk.shown[twin] == desk.shown[DisplayID(1)])
    }

    @Test("a screen it already drew for is left as macOS restores it")
    func reconnectIsLeftAlone() async throws {
        let desk = try await worn()
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        desk.sets = []
        desk.draws = []
        desk.core.state.workspaces.removeDisplay(tall)
        await desk.report()
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.sets.isEmpty)
    }

    @Test("a chosen picture is never drawn for")
    func photoIsLeftAlone() async throws {
        let desk = Fixture(Fixture.wide)
        await desk.report()
        _ = try desk.core.copyLook(
            desk.glass,
            choosing: WallpaperLibraryTests.png()
        )
        desk.sets = []
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.sets.isEmpty)
    }

    @Test("a launch draws and sets nothing")
    func launchIsNoConnect() async throws {
        let desk = try await worn()
        desk.core.lookWallpaperSeams.knownDisplays = nil
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.sets.isEmpty)
    }

    @Test("a wear on a screen it has none for draws that screen's")
    func wearDrawsTheMissing() async throws {
        let desk = try await worn()
        let copy = try #require(desk.saved("Glass 2"))
        desk.core.wearLook(desk.bundled("Pill"))
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.isEmpty)
        desk.core.wearLook(copy)
        await desk.drawn()
        #expect(desk.draws.map(\.size) == [Fixture.tall])
        #expect(desk.sets.contains(tall))
        #expect(desk.saved("Glass 2")?.wallpaper?.names.count == 2)
    }

    @Test("a look picked while it draws keeps its own wallpaper")
    func wornMeanwhileWins() async throws {
        let desk = try await worn()
        desk.connect(Fixture.tall)
        desk.core.handleScreenChange(announcing: false)
        desk.core.wearLook(desk.bundled("Pill"))
        await desk.drawn()
        #expect(desk.live == nil)
        #expect(desk.sets.isEmpty)
        #expect(desk.saved("Glass 2")?.wallpaper?.names.count == 1)
    }

    /// An undrawable look still gives the screen a picture, and
    /// records none for it.
    @Test("a build without the drawing sets the closest picture")
    func undrawableFallsBack() async throws {
        let desk = try await worn()
        desk.core.lookWallpaperSeams.draw = { _, _, _ in nil }
        let held = desk.live
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.sets == [tall])
        #expect(desk.live == held)
        #expect(desk.saved("Glass 2")?.wallpaper == held)
    }

    @Test("a lower resolution of one shape needs no new drawing")
    func smallerIsCovered() {
        let canvas = ScreenCanvas(
            points: CGSize(width: 80, height: 50),
            scale: 2
        )
        #expect(canvas.isCovered(by: CGSize(width: 160, height: 100)))
        #expect(canvas.isCovered(by: CGSize(width: 320, height: 200)))
        #expect(!canvas.isCovered(by: CGSize(width: 80, height: 50)))
        #expect(!canvas.isCovered(by: CGSize(width: 160, height: 90)))
        #expect(!canvas.isCovered(by: CGSize(width: 100, height: 160)))
    }
}
