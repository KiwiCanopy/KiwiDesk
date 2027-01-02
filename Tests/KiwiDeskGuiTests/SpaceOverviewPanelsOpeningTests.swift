import AppKit
import CoreVideo
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An opening with no window pictures, and one that loses them
/// (#4528). No panel is ordered in and nothing is captured.
@Suite("Opening the Space overview without pictures (#4528)")
@MainActor
struct SpaceOverviewPanelsOpeningTests {
    @MainActor
    private final class Fixture {
        let controller = SpaceOverviewController(core: makeTestCore())
        let rig: SpaceOverviewRig
        var due: [@MainActor () -> Void] = []
        var made = 0
        var cards = 0
        var isGranted = true

        init(_ mode: SpaceOverviewArt.Mode) {
            rig = SpaceOverviewRig(
                [
                    [.init(id: "1", windows: [1], isShown: true)],
                    [.init(id: "2", windows: [2], isShown: true)],
                ],
                lacksPictures: mode == .panels
            )
            rig.open()
            controller.after = { [unowned self] _, work in due.append(work) }
            controller.reduceMotion = { true }
            controller.readWallpaper = { _ in nil }
            controller.permission.defaults = makeScratchDefaults()
            controller.permission.front = { [unowned self] _ in cards += 1 }
            controller.makePictures = { [unowned self] in
                made += 1
                return WindowPictures(
                    access: ScreenCaptureAccess(
                        isGranted: { [unowned self] in isGranted },
                        request: { false }
                    ),
                    backend: Nothing()
                )
            }
            controller.opening = controller.makeOpening(rig.model)
        }

        /// macOS's check says yes, whatever a capture gets.
        func allow() {
            controller.core.appVerbs.pictures = PicturePermission(
                access: ScreenCaptureAccess(
                    isGranted: { true },
                    request: { true }
                ),
                readAsked: { true },
                noteAsked: {},
                openPane: { _ in }
            )
        }

        func runDue() {
            while !due.isEmpty {
                let now = due
                due = []
                for work in now { work() }
            }
        }
    }

    private struct Nothing: WindowPictureBackend {
        func still(of want: WindowPictures.Want) async -> WindowPicture? {
            nil
        }

        func start(
            _ want: WindowPictures.Want,
            deliver: @escaping @Sendable (WindowPicture) -> Void,
            stopped: @escaping @Sendable (WindowPictureStop) -> Void
        ) async throws -> any WindowPictureStream {
            throw CancellationError()
        }
    }

    private static func picture() throws -> WindowPicture {
        var made: CVPixelBuffer?
        CVPixelBufferCreate(nil, 4, 4, kCVPixelFormatType_32BGRA, nil, &made)
        return WindowPicture(try #require(made))
    }

    /// The first use of the picture source can make macOS ask.
    @Test("without the permission no picture source is made")
    func noSource() {
        let panels = Fixture(.panels)
        #expect(panels.made == 0)
        #expect(panels.controller.opening?.pictures == nil)
        #expect(panels.controller.opening?.art.mode == .panels)
        #expect(panels.rig.model.lacksPictures)
        let pictures = Fixture(.pictures)
        #expect(pictures.made == 1)
        #expect(!pictures.rig.model.lacksPictures)
    }

    @Test("the permission decides which of the two opens")
    func chosen() {
        let fixture = Fixture(.panels)
        #expect(fixture.controller.makeModel(on: nil).lacksPictures)
        fixture.allow()
        #expect(!fixture.controller.makeModel(on: nil).lacksPictures)
    }

    /// Else the next opening tries again, and the next, for good.
    @Test("a refusal counts as off, whatever macOS's check says")
    func deniedCounts() {
        let fixture = Fixture(.pictures)
        fixture.allow()
        fixture.isGranted = false
        #expect(fixture.controller.core.allowsWindowPictures)
        fixture.controller.askFirst()
        #expect(!fixture.controller.core.allowsWindowPictures)
    }

    @Test("it draws at once, or once every wallpaper is read")
    func draws() async throws {
        let plain = Fixture(.panels)
        plain.controller.askFirst()
        #expect(plain.controller.opening?.isDrawn == true)
        let fixture = Fixture(.panels)
        let picture = try Self.picture()
        fixture.controller.readWallpaper = { _ in Task { picture } }
        fixture.controller.askFirst()
        #expect(fixture.controller.opening?.isDrawn == false)
        let isDrawn = await pollUntil {
            fixture.controller.opening?.isDrawn == true
        }
        #expect(isDrawn)
        #expect(fixture.controller.opening?.art.wallpapers.count == 2)
    }

    /// A Desktop switch reads them again, and the slower first answer
    /// is the last Desktop's.
    @Test("a wallpaper read before the last one is dropped")
    func staleWallpaper() async throws {
        let fixture = Fixture(.panels)
        let picture = try Self.picture()
        let old = Task<WindowPicture?, Never> { picture }
        fixture.controller.readWallpaper = {
            $0 == DisplayID(1) ? old : nil
        }
        fixture.controller.askFirst()
        fixture.controller.readWallpaper = {
            guard $0 == DisplayID(2) else { return nil }
            return Task { @MainActor in
                _ = await old.value
                for _ in 0..<20 { await Task.yield() }
                return picture
            }
        }
        fixture.controller.findWallpapers()
        let isRead = await pollUntil {
            fixture.controller.opening?.readsWallpapers.isEmpty == true
        }
        #expect(isRead)
        let read = try #require(fixture.controller.opening?.art.wallpapers)
        #expect(Array(read.keys) == [DisplayID(2)])
    }

    @Test("titles that change are read once, and only where one is written")
    func titles() {
        let pictures = Fixture(.pictures)
        pictures.controller.titleChanged()
        #expect(pictures.due.isEmpty)
        // A cell plate among the pictures has its title written.
        pictures.rig.desk[0][0].windows = [1, 8]
        pictures.rig.desk[0][0].plated = [8]
        pictures.rig.model.reload()
        pictures.controller.titleChanged()
        #expect(pictures.due.count == 1)
        // So has a window on a Space's App Bar.
        let bars = Fixture(.pictures)
        bars.rig.shelves["1"] = SpaceOverviewShelvesTests.shelf(
            "1",
            window: 1
        )
        bars.rig.model.readShelf()
        bars.controller.titleChanged()
        #expect(bars.due.count == 1)
        let fixture = Fixture(.panels)
        fixture.rig.desk[0][0].windows = [1, 3]
        for _ in 0..<5 { fixture.controller.titleChanged() }
        #expect(fixture.due.count == 1)
        fixture.runDue()
        #expect(fixture.rig.model.place(of: WindowID(3)) != nil)
        fixture.controller.titleChanged()
        #expect(fixture.due.count == 1)
    }

    @Test("sizes that change are read once, where pictures show (#4576)")
    func sizes() {
        let panels = Fixture(.panels)
        panels.controller.windowResized()
        #expect(panels.due.isEmpty)
        let fixture = Fixture(.pictures)
        fixture.rig.desk[0][0].sizes = [1: CGSize(width: 300, height: 700)]
        for _ in 0..<5 { fixture.controller.windowResized() }
        #expect(fixture.due.count == 1)
        fixture.runDue()
        let window = fixture.rig.model.columns[0].spaces[0].window(WindowID(1))
        #expect(window?.size == CGSize(width: 300, height: 700))
    }

    /// Nobody saw it, so the shortcut would seem dead.
    @Test("a refusal before the first draw starts over without pictures")
    func deniedUnseen() {
        let fixture = Fixture(.pictures)
        fixture.isGranted = false
        fixture.controller.askFirst()
        #expect(!fixture.controller.isOpen)
        fixture.runDue()
        #expect(fixture.cards == 1)
    }

    @Test("a refusal, or a stop, in a drawn overview only closes it")
    func endedSeen() throws {
        for why in [WindowPictures.End.denied, .stopped] {
            let fixture = Fixture(.pictures)
            fixture.controller.askFirst()
            fixture.controller.draw()
            #expect(fixture.controller.isOpen)
            try #require(fixture.controller.opening?.pictures).onEnded(why)
            #expect(!fixture.controller.isOpen)
            fixture.runDue()
            #expect(fixture.cards == 0, "\(why)")
        }
    }
}
