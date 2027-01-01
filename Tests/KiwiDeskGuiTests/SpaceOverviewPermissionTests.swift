import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The way to window pictures (#4528): the card once, then the line
/// and Settings.
@Suite("The Space overview's permission (#4528)")
@MainActor
struct SpaceOverviewPermissionTests {
    @MainActor
    private final class Fixture {
        let core = makeTestCore()
        let card: SpaceOverviewPermission
        var isGranted = false
        var hasAsked = false
        var requests = 0
        var pages: [URL] = []
        var opens = 0
        var fronts = 0

        init() {
            card = SpaceOverviewPermission(core: core)
            card.defaults = makeScratchDefaults()
            card.front = { [unowned self] _ in fronts += 1 }
            core.appVerbs.pictures = PicturePermission(
                access: ScreenCaptureAccess(
                    isGranted: { [unowned self] in isGranted },
                    request: { [unowned self] in
                        requests += 1
                        return isGranted
                    }
                ),
                readAsked: { [unowned self] in hasAsked },
                noteAsked: { [unowned self] in hasAsked = true },
                openPane: { [unowned self] in pages.append($0) }
            )
        }

        func stands() -> Bool { card.standsFirst { self.opens += 1 } }
    }

    @Test("the card comes once, and Not Now opens the overview")
    func once() {
        let fixture = Fixture()
        #expect(fixture.stands())
        #expect(fixture.card.window != nil)
        #expect(fixture.opens == 0)
        fixture.card.notNow()
        #expect(fixture.opens == 1)
        #expect(fixture.card.window == nil)
        #expect(!fixture.stands())
        #expect(fixture.requests == 0)
    }

    /// A quit under the card counts as shown.
    @Test("the shortcut again brings the card forward")
    func forward() throws {
        let fixture = Fixture()
        #expect(fixture.stands())
        let window = try #require(fixture.card.window)
        #expect(fixture.stands())
        #expect(fixture.card.window === window)
        #expect(fixture.fronts == 2)
        #expect(!fixture.card.windowShouldClose(window))
        #expect(fixture.opens == 1)
    }

    @Test("no card for a user macOS has asked already")
    func asked() {
        let fixture = Fixture()
        fixture.hasAsked = true
        #expect(!fixture.stands())
        #expect(fixture.card.window == nil)
    }

    /// Switched on by hand, then taken back: its request never shows.
    @Test("a refused picture leads to System Settings, with no card")
    func refused() {
        let fixture = Fixture()
        fixture.isGranted = true
        fixture.core.noteWindowPicturesDenied()
        #expect(!fixture.stands())
        #expect(fixture.core.nextPicturePermissionStep == .systemSettings)
    }

    /// The overview would cover macOS's request.
    @Test(
        "Allow asks macOS, and opens the overview only if it is allowed",
        arguments: [false, true]
    )
    func allow(granted: Bool) {
        let fixture = Fixture()
        #expect(fixture.stands())
        fixture.isGranted = granted
        fixture.card.allow()
        #expect(fixture.opens == (granted ? 1 : 0))
        #expect(fixture.requests == (granted ? 0 : 1))
        #expect(fixture.hasAsked == !granted)
        #expect(fixture.pages.isEmpty)
    }

    @Test("the Settings row shows macOS's answer and leads to it")
    func settingsRow() {
        LocalizationManager.shared.select("en")
        let fixture = Fixture()
        let model = makeTestModel(core: fixture.core)
        model.refreshPicturePermission()
        #expect(model.picturePermissionStep == .request)
        let words = SpaceOverviewCardWords.self
        #expect(words.picturesButton(.request) == "Allow…")
        model.openPicturePermission()
        #expect(fixture.requests == 1)
        #expect(model.picturePermissionStep == .systemSettings)
        #expect(
            words.picturesButton(model.picturePermissionStep)
                == "Open System Settings"
        )
        model.openPicturePermission()
        #expect(fixture.pages == [PicturePermission.pane])
        fixture.isGranted = true
        model.refreshPicturePermission()
        #expect(model.picturePermissionStep == .none)
        #expect(words.pictures(model.picturePermissionStep).hasPrefix("On."))
    }
}
