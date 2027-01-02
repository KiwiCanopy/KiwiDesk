import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What an open overview answers to (#4528), over an opening built by
/// hand: no panel is ordered in and nothing is captured.
@Suite("The open Space overview (#4528)")
@MainActor
struct SpaceOverviewOpeningTests {
    @MainActor
    private final class Fixture {
        let controller = SpaceOverviewController(core: makeTestCore())
        let rig = SpaceOverviewRig([
            [.init(id: "1", windows: [1], isShown: true)],
            [.init(id: "2", windows: [2], isShown: true)],
        ])
        var due: [@MainActor () -> Void] = []

        init() {
            rig.open()
            controller.after = { [unowned self] _, work in due.append(work) }
            let field = SpaceOverviewField(frame: .zero)
            let views = rig.model.columns.map {
                SpaceOverviewView(
                    model: rig.model,
                    column: $0,
                    art: SpaceOverviewArt(),
                    look: SpaceBarLook(),
                    ringHex: "#FFFFFF",
                    showsLine: false
                )
            }
            field.screens = views
            controller.opening = SpaceOverviewController.Opening(
                model: rig.model,
                art: SpaceOverviewArt(),
                pictures: WindowPictures(
                    access: ScreenCaptureAccess(
                        isGranted: { false },
                        request: { false }
                    ),
                    backend: NoPictures()
                ),
                panels: [],
                views: views,
                keys: SpaceOverviewKeyPanel(.zero),
                field: field
            )
        }

        func runDue() {
            let now = due
            due = []
            for work in now { work() }
        }
    }

    private struct NoPictures: WindowPictureBackend {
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

    /// A turn's events owe one read, and the next turn owes its own.
    @Test("many changes in one turn are read once")
    func oneRead() {
        let fixture = Fixture()
        fixture.rig.desk[0][0].windows = [1, 3]
        for _ in 0..<4 { fixture.controller.oweRead() }
        #expect(fixture.due.count == 1)
        #expect(fixture.rig.model.place(of: WindowID(3)) == nil)
        fixture.runDue()
        #expect(fixture.rig.model.place(of: WindowID(3)) != nil)
        fixture.controller.oweRead()
        #expect(fixture.due.count == 1)
    }

    @Test("a font that comes or goes is read while it is open")
    func fontSet() {
        let fixture = Fixture()
        fixture.controller.watch()
        #expect(fixture.due.isEmpty)
        NotificationCenter.default.post(
            name: NSFont.fontSetChangedNotification,
            object: nil
        )
        #expect(fixture.due.count == 1)
        fixture.controller.closeAtOnce()
    }

    /// The first frame is a picture of the desk, its bars included.
    @Test("the shown Spaces have their bars in the first frame")
    func firstFrameBars() throws {
        let fixture = Fixture()
        for (id, window) in [(SpaceID("1"), UInt32(1)), ("2", 2)] {
            fixture.rig.shelves[id] = SpaceOverviewShelvesTests.shelf(
                id,
                window: window,
                bounds: SpaceOverviewRig.frame(Int(window) - 1)
            )
        }
        fixture.controller.draw()
        let views = try #require(fixture.controller.opening?.views)
        #expect(views.map(\.shelfBoxes.count) == [1, 1])
        #expect(
            fixture.rig.shelfReads.sorted { $0.raw < $1.raw } == ["1", "2"]
        )
    }

    @Test("bars are built while the first pictures are awaited")
    func barsAhead() throws {
        let fixture = Fixture()
        for (id, window) in [(SpaceID("1"), UInt32(1)), ("2", 2)] {
            fixture.rig.shelves[id] = SpaceOverviewShelvesTests.shelf(
                id,
                window: window,
                bounds: SpaceOverviewRig.frame(Int(window) - 1)
            )
        }
        fixture.controller.prepareShelves()
        // One a turn.
        #expect(fixture.rig.shelfReads.count == 1)
        #expect(fixture.due.count == 1)
        fixture.runDue()
        #expect(fixture.rig.shelfReads.count == 2)
        let columns = fixture.rig.model.columns
        #expect(columns.map { $0.spaces[0].bars.pictures.count } == [1, 1])
        fixture.controller.draw()
        #expect(fixture.rig.shelfReads.count == 2)
    }

    @Test("only the key panel's loss of the keyboard closes it")
    func resign() throws {
        let fixture = Fixture()
        let name = NSWindow.didResignKeyNotification
        fixture.controller.windowDidResignKey(
            Notification(name: name, object: SpaceOverviewPanel(.zero))
        )
        #expect(fixture.controller.isOpen)
        let keys = try #require(fixture.controller.opening?.keys)
        fixture.controller.windowDidResignKey(
            Notification(name: name, object: keys)
        )
        #expect(!fixture.controller.isOpen)
    }

    /// The key panel is the one window VoiceOver is in.
    @Test("each screen's Spaces are read from the key panel")
    func reachable() throws {
        let fixture = Fixture()
        let opening = try #require(fixture.controller.opening)
        let children = try #require(opening.field.accessibilityChildren())
        #expect(children.first as? NSTextField === opening.field.field)
        let screens = children.compactMap { $0 as? SpaceOverviewView }
        #expect(screens.map(\.column.display) == [DisplayID(1), DisplayID(2)])
        for screen in screens {
            #expect(screen.accessibilityChildren()?.isEmpty == false)
        }
    }

    /// A vertical Scrolling row's end window reaches past its Space.
    @Test("a window is cut at its Space's top and bottom, not its sides")
    func clipped() throws {
        let layer = SpaceOverviewWindowLayer()
        let rect = CGRect(x: -40, y: 60, width: 200, height: 100)
        layer.draw(
            rect,
            picture: nil,
            standIn: .init(
                icon: nil,
                title: nil,
                ink: .black,
                room: SpaceOverviewRoom(size: rect.size),
                scale: 2
            ),
            look: .init(
                radius: 8,
                fades: false,
                isLifted: false,
                isPlate: false,
                fill: .white,
                edge: .black,
                edgeWidth: 1,
                grow: 1,
                isRaised: false,
                showsPlaceholder: true
            ),
            paint: SpaceOverviewPaint(
                try #require(NSAppearance(named: .aqua)),
                ring: "#FFFFFF"
            )
        )
        layer.clip(to: CGRect(x: 0, y: 0, width: 300, height: 200))
        #expect(layer.box.frame == rect)
        layer.clip(to: CGRect(x: 0, y: 100, width: 300, height: 200))
        #expect(layer.box.masksToBounds)
        #expect(
            layer.box.frame
                == CGRect(x: -40, y: 100, width: 200, height: 60)
        )
        #expect(layer.box.sublayers?.first?.frame.minY == -40)
    }

    /// Return and Esc have keys; the ground is the pointer's Esc.
    @Test("a click beside the Spaces closes, a longer pull does not")
    func groundCloses() throws {
        let fixture = Fixture()
        let view = try #require(fixture.controller.opening?.views.first)
        func press(_ x: CGFloat, _ y: CGFloat, to end: CGFloat) throws {
            let start = CGPoint(x: x, y: y)
            view.mouseDown(with: try event(.leftMouseDown, start, on: view))
            let last = CGPoint(x: end, y: y)
            view.mouseUp(with: try event(.leftMouseUp, last, on: view))
        }
        try press(5, 400, to: 40)
        #expect(fixture.rig.closes == 0)
        try press(500, 400, to: 500)
        #expect(fixture.rig.closes == 0)
        #expect(fixture.rig.picks.count == 1)
        try press(5, 400, to: 5)
        #expect(fixture.rig.closes == 1)
    }

    private func event(
        _ type: NSEvent.EventType,
        _ point: CGPoint,
        on view: NSView
    ) throws -> NSEvent {
        try #require(
            NSEvent.mouseEvent(
                with: type,
                location: view.convert(point, to: nil),
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            )
        )
    }

    /// The hand still holds the button after Esc, and after a close.
    @Test(
        "a window put back is not taken up by the same press",
        arguments: [false, true]
    )
    func spentPress(closes: Bool) throws {
        let fixture = Fixture()
        let view = try #require(fixture.controller.opening?.views.first)
        let from = try #require(fixture.rig.middle(of: 1))
        let to = try #require(fixture.rig.middle(of: 2))
        view.mouseDown(with: try event(.leftMouseDown, from, on: view))
        view.mouseDragged(with: try event(.leftMouseDragged, to, on: view))
        #expect(fixture.rig.model.lift?.target == "2")
        if closes {
            fixture.controller.close()
        } else {
            fixture.rig.model.press(.escape)
        }
        #expect(fixture.rig.model.lift == nil)
        view.mouseDragged(with: try event(.leftMouseDragged, to, on: view))
        #expect(fixture.rig.model.lift == nil)
        view.mouseUp(with: try event(.leftMouseUp, to, on: view))
        #expect(fixture.rig.moves.isEmpty)
        #expect(fixture.rig.picks.isEmpty)
    }

    @Test("a pick closes it, one the desk no longer has does not")
    func pickCloses() throws {
        let fixture = Fixture()
        let pick = SpaceOverviewModel.Pick(
            selection: try #require(fixture.rig.model.selection),
            lineup: nil
        )
        fixture.rig.desk[0] = [.init(id: "1", windows: [5], isShown: true)]
        fixture.controller.pick(pick)
        #expect(fixture.controller.isOpen)
        fixture.rig.desk[0] = [.init(id: "3", windows: [1], isShown: true)]
        fixture.controller.pick(pick)
        #expect(fixture.controller.isOpen)
        #expect(fixture.rig.deadKeys == 2)
        #expect(fixture.rig.space == "3")
        fixture.controller.pick(
            .init(
                selection: try #require(fixture.rig.model.selection),
                lineup: nil
            )
        )
        #expect(!fixture.controller.isOpen)
        for _ in 0..<4 { fixture.runDue() }
        #expect(fixture.controller.leaving.isEmpty)
        #expect(fixture.controller.clock == nil)
    }

    @Test("a lineup that no longer holds the Space is not shown")
    func lineupStands() throws {
        let rig = Fixture().rig
        let pick = SpaceOverviewModel.Pick(
            selection: try #require(rig.model.selection),
            lineup: "A"
        )
        #expect(!SpaceOverviewController.stands(pick, rig.overview))
        rig.lineups = [.init(name: "A", spaces: ["2"])]
        #expect(!SpaceOverviewController.stands(pick, rig.overview))
        rig.lineups = [.init(name: "A", spaces: ["1", "2"])]
        #expect(SpaceOverviewController.stands(pick, rig.overview))
    }
}
