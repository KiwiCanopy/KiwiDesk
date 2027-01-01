import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The one act that leads to Screen Recording (#4528), and what a
/// caller hears about it.
@Suite("The window pictures' permission (#4528)", .serialized)
@MainActor
struct PicturePermissionTests {
    @MainActor
    private final class Mac {
        let core = makeTestCore()
        var isGranted = false
        var hasAsked = false
        var requests = 0
        var pages: [URL] = []

        init() {
            core.appVerbs.pictures = PicturePermission(
                access: ScreenCaptureAccess(
                    isGranted: { [unowned self] in isGranted },
                    request: { [unowned self] in
                        requests += 1
                        return false
                    }
                ),
                readAsked: { [unowned self] in hasAsked },
                noteAsked: { [unowned self] in hasAsked = true },
                openPane: { [unowned self] in pages.append($0) }
            )
        }

        func reply() throws -> [String: JSONValue] {
            let reply = core.execute("space_overview.open_permission")
            #expect(reply.isSuccess)
            guard case .object(let fields)? = reply.data else {
                Issue.record("no object")
                return [:]
            }
            return fields
        }
    }

    @Test("macOS is asked once, then its page opens, then nothing")
    func steps() throws {
        let mac = Mac()
        #expect(try mac.reply()["opened"] == .string("request"))
        #expect((mac.requests, mac.pages.count) == (1, 0))
        #expect(try mac.reply()["opened"] == .string("system_settings"))
        #expect((mac.requests, mac.pages.count) == (1, 1))
        #expect(
            try mac.reply()["window_previews"]
                == .object(["allowed": .bool(false)])
        )
        mac.isGranted = true
        let on = try mac.reply()
        #expect(on["opened"] == .string("none"))
        #expect(on["window_previews"] == .object(["allowed": .bool(true)]))
        #expect(on["note"]?.stringValue?.contains("already on") == true)
        #expect((mac.requests, mac.pages.count) == (1, 2))
    }

    /// A line of `init.lua` would open System Settings at each reload.
    @Test("it is refused while the config loads")
    func refusedAtLoad() {
        let mac = Mac()
        mac.core.configLoading = true
        #expect(!mac.core.execute("space_overview.open_permission").isSuccess)
        #expect((mac.requests, mac.pages.count) == (0, 0))
    }

    /// macOS can go on saying yes to a running app after the user took
    /// the permission back.
    @Test("a refused picture counts as off, until macOS says no and yes")
    func denied() {
        let mac = Mac()
        mac.isGranted = true
        #expect(mac.core.allowsWindowPictures)
        mac.core.noteWindowPicturesDenied()
        #expect(!mac.core.allowsWindowPictures)
        #expect(mac.core.openPicturePermission() == .systemSettings)
        #expect(mac.requests == 0)
        mac.isGranted = false
        #expect(!mac.core.allowsWindowPictures)
        mac.isGranted = true
        #expect(mac.core.allowsWindowPictures)
    }

    /// macOS's check cannot tell that it is allowed again.
    @Test("after System Settings a refused picture is tried once more")
    func triedAgain() {
        let mac = Mac()
        mac.isGranted = true
        mac.core.noteWindowPicturesDenied()
        #expect(!mac.core.triesWindowPictures())
        mac.core.openPicturePermission()
        #expect(!mac.core.allowsWindowPictures)
        #expect(mac.core.triesWindowPictures())
        #expect(mac.core.allowsWindowPictures)
        mac.core.noteWindowPicturesDenied()
        #expect(!mac.core.triesWindowPictures())
    }

    /// It would cover macOS's request.
    @Test("an open overview closes first, and stays where pictures are on")
    func closesFirst() {
        let mac = Mac()
        var asked: [Int] = []
        mac.core.mouse.gestures.closeSpaceOverview = {
            asked.append(mac.requests)
            return true
        }
        mac.core.openPicturePermission()
        #expect(asked == [0])
        mac.isGranted = true
        mac.core.openPicturePermission()
        #expect(asked == [0])
    }

    @Test("get_config_status says whether pictures are allowed")
    func status() {
        let mac = Mac()
        func allowed() -> JSONValue? {
            guard
                case .object(let fields)? =
                    mac.core.execute("get_config_status").data,
                case .object(let pictures)? = fields["window_previews"]
            else { return nil }
            return pictures["allowed"]
        }
        #expect(allowed() == .bool(false))
        mac.isGranted = true
        #expect(allowed() == .bool(true))
        #expect(mac.requests == 0)
    }

    @Test("a title change is told, with no retile")
    func titleChange() {
        let core = makeTestCore()
        var told = 0
        core.onTitleChange = { told += 1 }
        core.handle(.windowTitleChanged(WindowID(7), "New"))
        #expect(told == 1)
    }

    @Test("a window's new size is told (#4576)")
    func resize() {
        let core = makeTestCore()
        var told = 0
        core.onWindowResize = { told += 1 }
        core.handle(
            .windowResized(
                WindowID(7),
                CGRect(x: 0, y: 0, width: 300, height: 200)
            )
        )
        #expect(told == 1)
    }
}
