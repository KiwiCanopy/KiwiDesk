import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// What KiwiVision keeps clear while a pocket window is out (#2446,
/// owner 2026-12-17): every out pocket window, and behind a focused
/// one the last window that is no pocket window.
@Suite("KiwiVision pocket", .serialized)
@MainActor
struct KiwiVisionPocketTests {
    @Test("at the default settings an out pocket window masks alone")
    func masksAtDefaults() {
        let desk = PocketVisionDesk()
        desk.focus(1)
        #expect(!desk.core.visionMasks)
        desk.takeOut(3)
        #expect(desk.core.visionMasks)
        #expect(desk.clear == [3])
        desk.core.state.pocketWindow(WindowID(3))
        #expect(!desk.core.visionMasks)
    }

    @Test("the pocket key's window and the last window stay clear")
    func commandPath() {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(3)
        desk.core.execute("pocket")
        #expect(desk.core.state.isPocketed(WindowID(3)))
        desk.focus(1)
        desk.core.execute("pocket")
        desk.focus(3)
        #expect(desk.clear == [1])
        // The window it came out over is no longer the last one.
        desk.focus(2)
        #expect(desk.clear == [3])
        desk.focus(3)
        #expect(desk.clear == [2])
    }

    @Test("every out pocket window is clear, the last window behind")
    func severalOut() {
        let desk = PocketVisionDesk()
        desk.takeOut(3, 4)
        desk.focus(1)
        #expect(desk.clear == [3, 4])
        desk.focus(3)
        #expect(desk.clear == [1, 4])
        desk.focus(4)
        #expect(desk.clear == [1, 3])
    }

    @Test(
        "nothing stands in for a last window that left",
        arguments: ["closed", "hidden", "pocketed", "elsewhere"]
    )
    func nothingStandsIn(_ how: String) {
        let desk = PocketVisionDesk()
        let last = WindowID(1)
        desk.takeOut(3)
        desk.focus(2)
        desk.focus(1)
        desk.focus(3)
        #expect(desk.clear == [1])
        switch how {
        case "closed":
            desk.core.state.apply(.windowDestroyed(last, wasMinimized: false))
        case "hidden": desk.core.state.apply(.windowHidden(last))
        case "pocketed":
            desk.takeOut(1)
            desk.core.state.pocketWindow(last)
        default: desk.core.state.workspaces.add(last, to: SpaceID("9"))
        }
        desk.core.updateVision()
        #expect(desk.core.visionTarget().target == 3)
        #expect(desk.clear.isEmpty)
    }

    @Test("under a lens the lens judges the last window")
    func lens() throws {
        let desk = PocketVisionDesk()
        desk.define(lensOver: "test.kiwi.app2")
        desk.takeOut(3, 4)
        desk.focus(1)
        desk.core.setVision(.lens("Writing"))
        desk.focus(3)
        #expect(desk.clear == [2, 4])
        let skip = try #require(desk.core.lensKeySkip())
        #expect(skip(WindowID(1)))
        for raw: UInt32 in 2...4 { #expect(!skip(WindowID(raw))) }
    }

    @Test("a native tab switch keeps the last window")
    func rekey() {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(3)
        let old = WindowID(1)
        let new = WindowID(11)
        desk.core.state.apply(.windowRekeyed(old, new))
        desk.core.handleWindowRekeyed(old: old, new: new)
        #expect(desk.clear == [11])
    }

    @Test("a launcher passing over is no last window")
    func launcher() {
        let desk = PocketVisionDesk()
        desk.create(5, overlay: true)
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(5)
        #expect(desk.core.state.workspaces.lastFocused == WindowID(5))
        desk.focus(3)
        #expect(desk.clear == [1])
    }

    @Test("turned on over a focused pocket window it finds the last")
    func turnedOnLate() {
        let desk = PocketVisionDesk()
        _ = desk.core.execute("kiwivision.toggle")
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(3)
        _ = desk.core.execute("kiwivision.toggle")
        #expect(desk.clear == [1])
    }

    @Test("KiwiDesk's own window in front leaves the pocket clear alone")
    func ownKeyWindow() {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(3)
        desk.core.eventLoop.ownKeyWindow = {
            OwnKeyWindowReading(number: 999_999, isDialog: false)
        }
        desk.core.updateVision()
        #expect(desk.core.visionTarget().target == 999_999)
        #expect(desk.clear == [3])
    }

    @Test("marking the focused window hands on to the one before it")
    func markedWhileFocused() {
        let desk = PocketVisionDesk()
        desk.focus(2)
        desk.focus(1)
        desk.focus(4)
        desk.takeOut(4)
        #expect(desk.clear == [1])
        desk.focus(1)
        desk.takeOut(1)
        #expect(desk.clear == [2, 4])
    }

    @Test(
        "a window marked while focused is no last window once it left",
        arguments: ["closed", "pocketed"]
    )
    func markedThenLeft(_ how: String) {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(4)
        desk.takeOut(4)
        desk.focus(3)
        #expect(desk.clear == [1, 4])
        if how == "closed" {
            desk.core.state.apply(
                .windowDestroyed(WindowID(4), wasMinimized: false)
            )
        } else {
            desk.core.state.pocketWindow(WindowID(4))
        }
        desk.core.updateVision()
        #expect(desk.clear == [1])
    }

    @Test("a hidden app's pocket window asks for no mask")
    func hiddenPocketWindow() {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        #expect(desk.core.visionMasks)
        desk.core.state.apply(.windowHidden(WindowID(3)))
        #expect(desk.core.state.pocketPhase(of: WindowID(3)) == .out)
        #expect(!desk.core.visionMasks)
    }

    @Test("a take-out still in flight opens no hole ahead of it")
    func heldTakeOut() {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        desk.core.tiler.applier.holdWrites([WindowID(3)], for: 600)
        #expect(desk.clear.isEmpty)
        // Only the pocket window's: a Space slide holds others.
        desk.core.tiler.applier.holdWrites([WindowID(1)], for: 600)
        desk.focus(3)
        #expect(desk.clear == [1])
        desk.focus(1)
        desk.core.tiler.applier.releaseAllHolds()
        #expect(desk.clear == [3])
    }

    @Test("an ordinary floating window still dims")
    func floatDims() {
        let desk = PocketVisionDesk()
        desk.core.state.setFloating(WindowID(2), true)
        desk.focus(2)
        desk.focus(1)
        #expect(!desk.core.visionMasks)
        desk.takeOut(3)
        #expect(desk.clear == [3])
    }

    /// The focus may have moved on mid-flight, and an app may report
    /// no move: the landing owes the hole itself.
    @Test("a take-out's landing re-masks the plates")
    func landingRemasks() async {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        #expect(desk.core.deferred.task(for: .visionMask) == nil)
        desk.core.holdRingThroughLanding(
            WindowID(3),
            target: CGRect(x: 0, y: 0, width: 300, height: 200),
            lands: 0
        )
        let start = ContinuousClock.now
        while desk.core.deferred.task(for: .visionMask) == nil,
            ContinuousClock.now - start < .seconds(30)
        {
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(desk.core.deferred.task(for: .visionMask) != nil)
        desk.core.deferred.cancel(.visionMask)
    }
}
