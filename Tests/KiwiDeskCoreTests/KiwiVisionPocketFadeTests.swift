import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// The desk the two KiwiVision pocket suites share: windows 1 and
/// 2, the pocket windows 3 and 4, KiwiVision on at its default settings.
@MainActor
struct PocketVisionDesk {
    let core: KiwiCore

    init() {
        core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-vision-pocket-\(UUID().uuidString)"
                )
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.eventLoop.ownKeyWindow = { nil }
        core.vision.listWindows = { [] }
        core.vision.reduceMotion = { false }
        for raw: UInt32 in 1...4 { create(raw) }
        _ = core.execute("kiwivision.toggle")
    }

    /// A frame of its own on the main screen, so a clear window is
    /// told by it and a fade has a place to draw.
    func create(_ raw: UInt32, overlay: Bool = false) {
        var window = ManagedWindow(
            id: WindowID(raw),
            pid: 900_000 + pid_t(raw),
            appName: "App\(raw)",
            appBundleID: "test.kiwi.app\(raw)",
            frame: CGRect(
                x: 100 + 10 * CGFloat(raw),
                y: 100,
                width: 300,
                height: 200
            )
        )
        window.isTransientOverlay = overlay
        core.state.apply(.windowCreated(window))
    }

    func takeOut(_ raw: UInt32...) {
        for raw in raw { core.state.markPocketWindow(WindowID(raw)) }
        core.updateVision()
    }

    func focus(_ raw: UInt32) {
        core.state.apply(.windowFocused(WindowID(raw)))
        core.updateVision()
    }

    func define(lensOver app: String, keepFocus: Bool = true) {
        _ = core.execute(
            "kiwivision.define_lens",
            args: [
                .object([
                    "name": .string("Writing"),
                    "apps": .array([.string(app)]),
                    "keep_focus": .bool(keepFocus),
                ])
            ]
        )
    }

    /// The windows the mask leaves clear, the target not among them.
    var clear: Set<UInt32> {
        let holes = core.visionRequest(refreshingList: true).windows
            .filter(\.clear).map(\.frame)
        let height = GeometryUtils.primaryHeight
        return Set(
            core.state.windows.all.map(\.id).filter { id in
                core.memberFrame(id).map {
                    holes.contains(
                        GeometryUtils.flip($0, primaryHeight: height)
                    )
                } ?? false
            }.map(\.raw)
        )
    }

    /// The windows faded so far, over every plate.
    var fades: [CGWindowID] {
        core.vision.plates.values
            .compactMap { $0 as? InertVisionPlate }
            .flatMap { $0.fades.map(\.window) }
    }
}

/// The leave fade around the pocket (#2417): a window that stays
/// clear never fades, one that stops being the last window does.
@Suite("KiwiVision pocket fades", .serialized)
@MainActor
struct KiwiVisionPocketFadeTests {
    @Test("focus between the pocket and the last window fades nothing")
    func staysClear() {
        let desk = PocketVisionDesk()
        desk.takeOut(3, 4)
        desk.focus(1)
        let before = desk.fades.count
        for raw: UInt32 in [3, 4, 1, 4] { desk.focus(raw) }
        #expect(desk.fades.count == before)
    }

    @Test("the window that stops being the last one fades")
    func lastFades() {
        let desk = PocketVisionDesk()
        #expect(!desk.core.vision.plates.isEmpty)
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(3)
        let before = desk.fades.count
        desk.focus(2)
        #expect(desk.fades.dropFirst(before).map { $0 } == [1])
    }

    @Test("a window that becomes a pocket window in place fades not")
    func markedInPlace() {
        let desk = PocketVisionDesk()
        desk.focus(1)
        let before = desk.fades.count
        desk.takeOut(1)
        desk.core.updateVision()
        #expect(desk.fades.count == before)
    }

    @Test("unmarking the focused pocket window fades the last window")
    func unmarked() {
        let desk = PocketVisionDesk()
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(3)
        let before = desk.fades.count
        desk.core.state.releasePocketWindow(WindowID(3))
        desk.core.updateVision()
        #expect(desk.fades.dropFirst(before).map { $0 } == [1])
    }

    @Test("under a lens the window left fades; the switch itself not")
    func lens() {
        let desk = PocketVisionDesk()
        desk.define(lensOver: "test.kiwi.app2", keepFocus: false)
        desk.takeOut(3)
        desk.focus(1)
        desk.focus(3)
        let before = desk.fades.count
        desk.core.setVision(.lens("Writing"))
        #expect(desk.core.visionLook.lens != nil)
        #expect(desk.fades.count == before)
        desk.focus(1)
        desk.focus(3)
        #expect(desk.fades.dropFirst(before).map { $0 } == [1])
    }
}
