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

    /// A monitor of the same model, on the number and under the id the
    /// first one freed: its identity alone tells the two apart.
    @Test("another monitor of one model gets the drawing")
    func strangerOfOneModelIsSet() async throws {
        let desk = try await worn()
        let home = desk.connect(Fixture.tall)
        await desk.report()
        desk.core.state.workspaces.removeDisplay(home)
        await desk.report()
        desk.sets = []
        desk.draws = []
        desk.connect(Fixture.tall)
        desk.uuids[home] = "office"
        desk.shown[home] = nil
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.sets == [home])
    }

    /// macOS numbers two screens of one model, which renames the first.
    @Test("a screen renamed as its twin connects is left alone")
    func renamedScreenIsLeftAlone() async throws {
        let desk = try await worn()
        let first = try #require(desk.core.state.workspaces.allDisplays.first)
        desk.core.state.workspaces.upsertDisplay(
            Display(id: first.id, name: "S0 (1)", frame: first.frame)
        )
        let twin = desk.connect(Fixture.wide)
        await desk.report()
        #expect(desk.sets == [twin])
    }

    @Test("a screen unplugged while it is drawn for gets it on return")
    func unpluggedWhileDrawnIsSet() async throws {
        let desk = try await worn()
        let tall = desk.connect(Fixture.tall)
        desk.core.handleScreenChange(announcing: false)
        desk.core.state.workspaces.removeDisplay(tall)
        await desk.drawn()
        #expect(desk.sets.isEmpty)
        desk.draws = []
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.sets == [tall])
    }

    /// A screen that wore the drawing and then changed shape: another
    /// screen's arrival draws for that one alone.
    @Test("another screen's arrival leaves a reshaped screen alone")
    func reshapedScreenIsLeftAlone() async throws {
        let desk = try await worn()
        let first = try #require(desk.core.state.workspaces.allDisplays.first)
        desk.core.state.workspaces.upsertDisplay(
            Display(
                id: first.id,
                name: first.name,
                frame: CGRect(x: 0, y: 0, width: 200, height: 100)
            )
        )
        let hand = URL(fileURLWithPath: "/hand.png")
        desk.shown[first.id] = hand
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.map(\.size) == [Fixture.tall])
        #expect(desk.sets == [tall])
        #expect(desk.shown[first.id] == hand)
    }

    /// Launched docked, the drawing picked on the road, docked again.
    @Test("a screen away as the drawing was picked gets it on return")
    func awayAtThePickIsDrawn() async throws {
        let desk = Fixture(Fixture.wide)
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        desk.core.state.workspaces.removeDisplay(tall)
        await desk.report()
        _ = try await desk.core.copyLookWithOwnWallpaper(desk.glass)
        desk.sets = []
        desk.draws = []
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.map(\.size) == [Fixture.tall])
        #expect(desk.sets == [tall])
    }

    /// A screen macOS gave a new id is the same screen.
    @Test("a screen back under a new id is left alone")
    func reKeyedScreenIsSeen() async throws {
        let desk = try await worn()
        let screen = try #require(
            desk.core.state.workspaces.allDisplays.first
        )
        desk.core.state.workspaces.removeDisplay(screen.id)
        desk.core.state.workspaces.upsertDisplay(
            Display(id: DisplayID(9), name: screen.name, frame: screen.frame)
        )
        desk.uuids[DisplayID(9)] = "uuid-1"
        await desk.report()
        #expect(desk.sets.isEmpty)
    }

    /// A profile picked before a screen joined holds fewer pictures
    /// than its look, whose own is worn at once.
    @Test("a profile behind its look wears the look's picture")
    func laggingProfileIsNotRedrawn() async throws {
        let desk = try await worn()
        let before = try #require(desk.live)
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        desk.sets = []
        desk.draws = []
        desk.shown = [:]
        desk.core.tiler.settings.lookWallpaper = nil
        desk.core.tiler.settings.lookWallpaper = before
        await desk.drawn()
        #expect(desk.draws.isEmpty)
        #expect(Set(desk.sets) == [DisplayID(1), tall])
    }

    @Test("a picture not synced here yet is waited for, not redrawn")
    func unsyncedIsNotRedrawn() async throws {
        let desk = try await worn()
        let held = try #require(desk.live)
        for name in held.names {
            try FileManager.default.removeItem(
                at: desk.core.wallpaperLibrary.url(of: name)
            )
        }
        #expect(desk.core.setWallpaper(held) == [1: .notInLibrary])
        await desk.drawn()
        #expect(desk.draws.isEmpty)
    }

    @Test("a look's picture still syncing holds a lagging profile's draw")
    func lookAheadOfSyncIsNotRedrawn() async throws {
        let desk = try await worn()
        let before = try #require(desk.live)
        desk.connect(Fixture.tall)
        await desk.report()
        let ahead = try #require(desk.live)
        for name in ahead.names.subtracting(before.names) {
            try FileManager.default.removeItem(
                at: desk.core.wallpaperLibrary.url(of: name)
            )
        }
        desk.draws = []
        desk.core.tiler.settings.lookWallpaper = nil
        desk.core.tiler.settings.lookWallpaper = before
        await desk.drawn()
        #expect(desk.draws.isEmpty)
    }

    /// A profile applied while the screen report still settles cancels
    /// that report, which owed the new screen its picture.
    @Test("an apply inside the settle still reaches the new screen")
    func supersededSettleStillDraws() async throws {
        let desk = try await worn()
        desk.core.timings.monitorSettleDelay = .seconds(60)
        let tall = desk.connect(Fixture.tall)
        desk.core.scheduleMonitorSettle()
        #expect(desk.core.monitorSettlePending)
        desk.core.supersedeMonitorSettle()
        for _ in 0..<50 where desk.core.lookWallpaperSeams.drawing == nil {
            await Task.yield()
        }
        await desk.drawn()
        #expect(desk.sets == [tall])
    }

    @Test("extending a look keeps a newer build's keys")
    func extendingKeepsUnknownKeys() async throws {
        let desk = try await worn()
        let store = desk.core.lookLibrary
        var look = try #require(store.libraryLooks().first)
        look.style["kiwishelf.future_knob"] = .number(7)
        try store.save(look)
        desk.connect(Fixture.tall)
        await desk.report()
        let kept = try #require(store.libraryLooks().first)
        #expect(kept.wallpaper?.names.count == 2)
        #expect(kept.style["kiwishelf.future_knob"] == .number(7))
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
        desk.core.lookWallpaperSeams.dressed = nil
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
