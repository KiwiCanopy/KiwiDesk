import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The looks step's Set Look's Wallpaper (#4115): the line beside the
/// button, what wakes Revert, and the ways a press is dropped.
@Suite("Onboarding look wallpaper (#4115)")
@MainActor
struct OnboardingWallpaperTests {
    private typealias Desk = OnboardingWallpaperDesk

    @Test("a press draws the worn look, sets it and reads on")
    func pressSets() async {
        let desk = Desk()
        #expect(
            desk.model.wallpaperLine == .replaces(revertReturnsIt: false)
        )
        await desk.press()
        #expect(desk.model.wallpaper.phase == .drawing("Glass"))
        desk.model.setLookWallpaper()
        await desk.drawn()
        #expect(desk.draws == ["Glass"], "a second press does nothing")
        #expect(desk.sets == ["Glass"])
        desk.shown(true)
        #expect(desk.model.wallpaperLine == .isOn)
        // The usual case: Revert has nothing to undo yet.
        #expect(!desk.model.hasLookChanges)
        desk.model.pickPalette(desk.palette("Sunset"))
        #expect(desk.model.wallpaperLine == .isOn)
        #expect(desk.model.hasLookChanges)
    }

    @Test("a look or palette click draws nothing")
    func clicksDrawNothing() async {
        let desk = Desk()
        desk.model.pickLook(desk.look("Pill"))
        desk.model.pickPalette(desk.palette("Sunset"))
        for _ in 0..<20 { await Task.yield() }
        #expect(desk.draws.isEmpty)
        #expect(desk.sets.isEmpty)
    }

    @Test("a starting look's own picture wakes Revert and words it")
    func ownPictureWakesRevert() async {
        let desk = Desk()
        desk.startsPictured = true
        #expect(desk.model.wallpaperLine == .replaces(revertReturnsIt: true))
        await desk.press()
        #expect(!desk.model.hasLookChanges)
        await desk.drawn()
        // Until macOS shows it, the promise stands beside a live Revert.
        #expect(desk.model.wallpaper.isDrawing)
        #expect(desk.model.wallpaperLine == .replaces(revertReturnsIt: true))
        #expect(desk.model.hasLookChanges)
        desk.model.revertLooks()
        #expect(desk.restores == 1)
        #expect(desk.model.wallpaper.phase == .rest)
        desk.shown(false)
        #expect(desk.model.wallpaper.phase == .rest, "a dropped press")
    }

    @Test("the worn look picked again keeps its picture")
    func samePickKeepsThePicture() async {
        let desk = Desk()
        await desk.press()
        await desk.drawn()
        desk.shown(true)
        desk.model.pickLook(desk.look("Glass"))
        #expect(desk.live.lookWallpaper != nil)
        #expect(!desk.model.hasLookChanges)
        desk.model.pickLook(desk.look("Pill"))
        #expect(
            desk.model.wallpaperLine == .replaces(revertReturnsIt: false)
        )
    }

    @Test("a failure says which half failed, announced once")
    func failuresAreSaid() async {
        let desk = Desk()
        await desk.press()
        await desk.drawn(false)
        #expect(desk.model.wallpaperLine == .failed(desk.lastWords))
        #expect(desk.sets.isEmpty)
        #expect(!desk.model.hasLookChanges)
        await desk.press()
        await desk.drawn()
        desk.shown(false)
        #expect(desk.model.wallpaperLine == .failed(desk.lastWords))
        #expect(
            desk.announced.filter { $0 != .cue }
                == [.drawingFailed, .setFailed]
        )
        desk.model.pickLook(desk.look("Pill"))
        #expect(desk.model.wallpaper.phase == .rest)
    }

    @Test("a slow drawing says so, a quick one does not")
    func cueWaits() async {
        let desk = Desk()
        await desk.press()
        for _ in 0..<20 { await Task.yield() }
        #expect(desk.model.wallpaper.drawingShown)
        #expect(desk.announced == [.cue])
        await desk.drawn()
        desk.shown(true)
        #expect(!desk.model.wallpaper.drawingShown)
        desk.model.wallpaper.patience = {
            try? await Task.sleep(for: .seconds(60))
        }
        await desk.press()
        await desk.drawn()
        #expect(!desk.model.wallpaper.drawingShown)
        desk.model.endPresentation()
    }

    enum Route: CaseIterable {
        case anotherLook, revert, close, replay, draft, profile
    }

    @Test("each cancel route sets nothing", arguments: Route.allCases)
    func cancelRoutes(_ route: Route) async {
        let desk = Desk()
        // Something for Revert to undo.
        desk.model.pickPalette(desk.palette("Sunset"))
        await desk.press()
        switch route {
        case .anotherLook: desk.model.pickLook(desk.look("Pill"))
        case .revert: desk.model.revertLooks()
        case .close: desk.model.endPresentation()
        case .replay: desk.model.beginPresentation(at: .looks)
        case .draft: desk.draftPending = true
        case .profile: desk.baselineLive = false
        }
        // The step's own acts drop it at once; the other two are read
        // when the drawing is done.
        if ![.draft, .profile].contains(route) {
            #expect(desk.model.wallpaper.phase == .rest)
        }
        await desk.drawn()
        #expect(desk.sets.isEmpty)
        #expect(desk.live.lookWallpaper == nil)
        #expect(desk.model.wallpaper.phase == .rest)
        #expect(!desk.model.wallpaper.drawingShown)
    }

    @Test("Continue, Back and a palette let a drawing land")
    func navigationLetsItLand() async {
        let desk = Desk()
        await desk.press()
        desk.model.pickPalette(desk.palette("Sunset"))
        desk.model.continueAfterLooks()
        #expect(desk.model.step != .looks)
        desk.model.goBack()
        await desk.drawn()
        #expect(desk.sets == ["Glass"])
    }

    /// The owner's ruling: what a press does to the wallpaper is read
    /// before it. Only a press already made changes the line.
    @Test("wherever the button can be pressed, the warning shows")
    func warningStandsBesideALiveButton() {
        LocalizationManager.shared.select("en")
        for returns in [false, true] {
            let line = OnboardingModel.WallpaperLine.replaces(
                revertReturnsIt: returns
            )
            #expect(OnboardingWallpaperRow.pressable(line, blockedBy: nil))
            let shown = OnboardingWallpaperRow.shown(line, blockedBy: nil)
            #expect(shown?.contains("This replaces your wallpaper") == true)
        }
        let lines: [OnboardingModel.WallpaperLine] = [
            .pickFirst, .replaces(revertReturnsIt: false),
            .replaces(revertReturnsIt: true), .isOn, .failed("x"),
        ]
        for line in lines {
            #expect(
                !OnboardingWallpaperRow.pressable(line, blockedBy: "draft")
            )
        }
        #expect(
            !OnboardingWallpaperRow.pressable(.pickFirst, blockedBy: nil)
        )
        // What a fresh step reads: never a line that skips the warning.
        let desk = Desk()
        #expect(
            desk.model.wallpaperLine == .replaces(revertReturnsIt: false)
        )
    }

    /// The stored drawing may no longer be on screen, so each tour
    /// warns before its first press, and promises no return of it.
    @Test("a replayed tour with the wallpaper stored opens on the warning")
    func replayOpensOnTheWarning() async {
        let desk = Desk()
        await desk.press()
        await desk.drawn()
        desk.shown(true)
        #expect(desk.model.wallpaperLine == .isOn)
        desk.startsPictured = true
        desk.model.endPresentation()
        desk.model.beginPresentation(at: .looks)
        #expect(desk.live.lookWallpaper != nil)
        #expect(
            desk.model.wallpaperLine == .replaces(revertReturnsIt: false)
        )
        await desk.press()
        await desk.drawn()
        desk.shown(true)
        #expect(desk.model.wallpaperLine == .isOn)
    }

    @Test("a wallpaper changed by hand takes the line back (#4125)")
    func handChangeIsSeen() async {
        let desk = Desk()
        await desk.press()
        await desk.drawn()
        desk.onScreen = false  // A landing reads too.
        desk.shown(true)
        #expect(desk.model.wallpaperLine != .isOn)
        desk.onScreen = true
        desk.model.refreshLooks()
        #expect(desk.model.wallpaperLine == .isOn)
        desk.onScreen = false
        desk.model.refreshLooks()
        #expect(desk.model.wallpaperLine != .isOn)
        // Revert sends the look's picture again, so it rereads too.
        desk.model.pickPalette(desk.palette("Sunset"))
        desk.onScreen = true
        desk.model.revertLooks()
        #expect(desk.model.wallpaperLine == .isOn)
    }

    @Test("no shipped look worn, or an unsaved draft, takes no press")
    func refusedPresses() {
        let desk = Desk()
        desk.draftPending = true
        desk.model.setLookWallpaper()
        #expect(desk.model.wallpaper.phase == .rest)
        desk.draftPending = false
        desk.model.shelfLooks = { [] }
        #expect(desk.model.wallpaperLine == .pickFirst)
        desk.model.setLookWallpaper()
        #expect(desk.model.wallpaper.phase == .rest)
    }
}
