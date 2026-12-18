import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Use Current Wallpaper keeps a shipped look's drawing (#4048): an
/// own look takes the drawing every screen shows, not a snapshot.
/// Any look holding a drawing, an edited copy included, draws a
/// screen of a new shape in the shipped look's colours.
@Suite("Use Current Wallpaper keeps a look's drawing (#4048)")
@MainActor
struct UseCurrentDrawingTests {
    typealias Fixture = LookDrawingFixture

    /// The own look's accent, unlike any shipped look's.
    private static let ownAccent = "#123456"

    /// A desk on a wide and a tall screen wearing Pill with its own
    /// drawing (Wear with Wallpaper), and an own look "Mine" holding
    /// no picture, painted otherwise.
    private func desk() async throws -> Fixture {
        let desk = Fixture(Fixture.wide, Fixture.tall)
        await desk.report()
        let pill = try #require(
            await desk.core.lookWithOwnWallpaper(desk.bundled("Pill"))
        )
        desk.core.wearPickedLook(pill) {}
        var paint = TilingSettings()
        paint.borderStyle.focusedColor = Self.ownAccent
        _ = try desk.core.saveLook(named: "Mine", from: paint)
        desk.sets = []
        desk.draws = []
        return desk
    }

    /// The library names the screens show.
    private func shown(_ desk: Fixture) -> Set<String> {
        Set(desk.shown.values.map(\.lastPathComponent))
    }

    /// Read back from the look file, so the stored `.drawn` is the
    /// encoder's own output, decoded.
    private func mine(_ desk: Fixture) throws -> LookWallpaper? {
        try desk.core.lookLibrary.libraryLooks().first {
            $0.name == "Mine"
        }?.wallpaper
    }

    @Test("every screen drawn stores the drawing, held only live")
    func allDrawnStoresTheDrawing() async throws {
        let desk = try await desk()
        let live = try #require(desk.live)
        #expect(desk.core.userLooks.map(\.name) == ["Mine"])
        let outcomes = await desk.core.useCurrentWallpaper(for: "Mine")
        #expect(outcomes == [1: .stored, 2: .stored])
        let held = try #require(try mine(desk))
        guard case .drawn(let look, _) = held else {
            Issue.record("expected the drawing, got \(held)")
            return
        }
        #expect(look == "Pill")
        #expect(held.names == live.names)
        #expect(shown(desk) == held.names)
    }

    @Test("a saved look's drawing is found when none is worn")
    func savedDrawingIsFound() async throws {
        let desk = try await desk()
        let copy = try #require(
            try await desk.core.copyLookWithOwnWallpaper(
                desk.bundled("Pill")
            )
        )
        desk.core.wearPickedLook(desk.glass) {}
        #expect(desk.live == nil)
        _ = await desk.core.useCurrentWallpaper(for: "Mine")
        let held = try #require(try mine(desk))
        #expect(held == copy.wallpaper)
    }

    @Test("a screen showing another picture keeps the snapshot")
    func mixedScreensArePerScreen() async throws {
        let desk = try await desk()
        let file =
            testTemporaryDirectory
            .appendingPathComponent(UUID().uuidString + ".png")
        try WallpaperLibraryTests.png(9).write(to: file)
        desk.shown[DisplayID(2)] = file
        _ = await desk.core.useCurrentWallpaper(for: "Mine")
        let held = try #require(try mine(desk))
        guard case .perScreen(let map) = held else {
            Issue.record("expected a per-screen map, got \(held)")
            return
        }
        #expect(Set(map.keys) == [1, 2])
        #expect(map[1].map { desk.live?.names.contains($0) } == true)
        #expect(map[2].map { desk.live?.names.contains($0) } == false)
    }

    /// A screen with no picture file (an Aerial, a colour) is no
    /// screen showing the drawing either.
    @Test("a screen showing no picture file keeps the snapshot")
    func unreadScreenIsASnapshot() async throws {
        let desk = try await desk()
        let first = try #require(desk.shown[DisplayID(1)])
        desk.shown[DisplayID(2)] = nil
        let outcomes = await desk.core.useCurrentWallpaper(for: "Mine")
        #expect(outcomes == [1: .stored, 2: .notPictureFile])
        #expect(try mine(desk) == .all(first.lastPathComponent))
    }

    /// The whole path: Wear with Wallpaper, Use Current Wallpaper on
    /// an own look, wear that look, then a screen of a new shape.
    @Test("an own look redraws a new shape in the shipped colours")
    func newShapeTakesTheShippedColours() async throws {
        let desk = try await desk()
        var pillPaint = TilingSettings()
        desk.bundled("Pill").admitted.apply(to: &pillPaint)
        let pillAccent = pillPaint.borderStyle.focusedColor
        try #require(pillAccent != Self.ownAccent)
        _ = await desk.core.useCurrentWallpaper(for: "Mine")
        let mine = try #require(desk.saved("Mine"))
        desk.core.wearPickedLook(mine) {}
        #expect(
            desk.core.tiler.settings.borderStyle.focusedColor
                == Self.ownAccent
        )
        #expect(desk.live == mine.wallpaper)
        let square = desk.connect(CGSize(width: 120, height: 120))
        await desk.report()
        #expect(desk.draws.map(\.look) == ["Pill"])
        #expect(desk.draws.map(\.accent) == [pillAccent])
        let name = try #require(desk.shown[square]?.lastPathComponent)
        #expect(try self.mine(desk)?.names.contains(name) == true)
    }

    /// A copy's colours, edited after Copy with Look's Own Wallpaper,
    /// never reach its picture (owner, 2026-12-18).
    @Test("an edited copy redraws a new shape in the shipped colours")
    func editedCopyTakesTheShippedColours() async throws {
        let desk = try await Fixture.worn()
        var glassPaint = TilingSettings()
        desk.glass.admitted.apply(to: &glassPaint)
        let glassAccent = glassPaint.borderStyle.focusedColor
        try #require(glassAccent != Self.ownAccent)
        var edited = desk.core.tiler.settings
        edited.borderStyle.focusedColor = Self.ownAccent
        _ = try desk.core.saveLook(named: "Glass 2", from: edited)
        let copy = try #require(desk.saved("Glass 2"))
        #expect(copy.wallpaper == desk.live)
        desk.core.wearPickedLook(copy) {}
        #expect(
            desk.core.tiler.settings.borderStyle.focusedColor
                == Self.ownAccent
        )
        desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.map(\.look) == ["Glass"])
        #expect(desk.draws.map(\.accent) == [glassAccent])
    }

    /// A full-screen app's outcome promises the look keeps what it
    /// held for that screen, which a drawing picked by shape breaks.
    @Test("a screen on a full-screen Space keeps the snapshot")
    func fullScreenIsNoDrawing() async throws {
        let desk = try await desk()
        // The override answers ahead of the seam set below, and
        // nothing suspends while it is cleared: no file is read.
        let pinned = NativeSpaces.currentSpaceIsUserOverride
        NativeSpaces.currentSpaceIsUserOverride = nil
        defer { NativeSpaces.currentSpaceIsUserOverride = pinned }
        desk.core.desktopMemory.liveSpaceIsUser = { $0 != "uuid-2" }
        let read = await desk.core.readCurrentWallpaper(
            keeping: nil,
            for: "Mine"
        )
        #expect(read.outcomes == [1: .stored, 2: .fullScreenSpace])
        guard case .all? = read.wallpaper else {
            Issue.record("expected the snapshot, got \(read.wallpaper as Any)")
            return
        }
    }

    /// A saved look of the drawing may name a picture still syncing;
    /// the copy holds only what this Mac has, so it is saved.
    @Test("Copy with Current Wallpaper keeps the drawing, minus a sync")
    func copyKeepsTheDrawing() async throws {
        let desk = try await desk()
        let live = try #require(desk.live)
        guard case .drawn(let look, let map) = live else {
            Issue.record("\(live)")
            return
        }
        var sibling = ShelfLook(name: "Elsewhere", style: [:], colors: [:])
        let syncing = String(repeating: "a", count: 64) + ".png"
        sibling.wallpaper = .drawn(
            look: look,
            map.merging([9: syncing]) {
                own,
                _ in own
            }
        )
        try desk.core.lookLibrary.save(sibling)
        #expect(desk.core.awaitsSync(try #require(sibling.wallpaper)))
        let made = try await desk.core.copyLookWithCurrentWallpaper(
            desk.glass
        )
        let copy = try #require(made.copy)
        #expect(copy.wallpaper == live)
        #expect(copy.wallpaper?.names.contains(syncing) == false)
    }

    /// A mark no shipped look answers to draws nothing, so no holder's
    /// or live colours reach a picture; the screen takes the closest
    /// held one.
    @Test("a drawing whose look no longer ships draws nothing")
    func unknownMarkDrawsNothing() async throws {
        let desk = try await Fixture.worn()
        guard case .drawn(_, let map)? = desk.live else {
            Issue.record("\(desk.live as Any)")
            return
        }
        let retired = LookWallpaper.drawn(look: "Retired", map)
        var copy = try #require(desk.saved("Glass 2"))
        copy.wallpaper = retired
        try desk.core.lookLibrary.save(copy)
        desk.core.tiler.settings.lookWallpaper = retired
        let tall = desk.connect(Fixture.tall)
        await desk.report()
        #expect(desk.draws.isEmpty)
        #expect(desk.shown[tall] == desk.shown[DisplayID(1)])
    }
}
