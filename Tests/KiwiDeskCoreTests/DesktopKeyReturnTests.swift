import Foundation
import Testing

@testable import KiwiDeskCore

/// Finder's window gets its key back once the user leaves the desktop
/// (#3848), or ⌘Tab to Finder would end on the desktop.
@Suite("The desktop gives Finder's key back (#3848)")
@MainActor
struct DesktopKeyReturnTests {
    private static let app: pid_t = 900_001
    private static let finder: pid_t = 900_002
    private static let taken = DesktopKeyTaken(
        pid: finder,
        window: WindowID(3)
    )

    private final class Desk {
        var key = DesktopKeyHandOver.Key.desktop
        var made: [WindowID] = []
        var onRead: () -> Void = {}
    }

    private func makeCore(_ desk: Desk) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-return-\(UUID().uuidString)")
        )
        core.frontmostPIDProvider = { Self.app }
        core.desktopYield.taken = Self.taken
        core.desktopYield.giveBack = .init(
            key: { _ in
                desk.onRead()
                return desk.key
            },
            makeMain: { desk.made.append($0) }
        )
        return core
    }

    private func leave(_ core: KiwiCore, for pid: pid_t) async {
        core.noteAppActivation(
            AppActivation(pid: pid, bundleID: nil, launchedAt: nil)
        )
        await core.desktopYield.returning?.value
    }

    @Test("Leaving gives the window its key back, once")
    func leavingGivesBack() async {
        let desk = Desk()
        let core = makeCore(desk)
        await leave(core, for: Self.app)
        await leave(core, for: Self.app)
        #expect(desk.made == [Self.taken.window])
        #expect(core.desktopYield.taken == nil)
    }

    @Test("The desktop's own app coming forward gives nothing back")
    func ownActivationKeeps() async {
        let desk = Desk()
        let core = makeCore(desk)
        await leave(core, for: Self.finder)
        #expect(desk.made.isEmpty)
        #expect(core.desktopYield.taken == Self.taken)
    }

    @Test(
        "A window the user picked, or no answer, keeps the app as it is",
        arguments: [DesktopKeyHandOver.Key.window(9), .unanswered]
    )
    func movedKeyStands(key: DesktopKeyHandOver.Key) async {
        let desk = Desk()
        desk.key = key
        let core = makeCore(desk)
        await leave(core, for: Self.app)
        #expect(desk.made.isEmpty)
    }

    /// An older raise lands behind the hand-over, with Finder in front.
    @Test("A late activation gives nothing back under the desktop")
    func appInFrontKeepsTheDesktop() async {
        let desk = Desk()
        let core = makeCore(desk)
        core.frontmostPIDProvider = { Self.finder }
        await leave(core, for: Self.app)
        #expect(desk.made.isEmpty)
        #expect(core.desktopYield.taken == Self.taken)
        core.frontmostPIDProvider = { Self.app }
        await leave(core, for: Self.app)
        #expect(desk.made == [Self.taken.window])
    }

    /// A give-back landing behind it would key the hidden window while
    /// the user is on the empty Space.
    @Test("A newer hand-over keeps the key, and the debt")
    func newerHandOverStands() async {
        let desk = Desk()
        let core = makeCore(desk)
        core.desktopYield.focus = { Self.finder }
        desk.onRead = { core.yieldToDesktop() }
        await leave(core, for: Self.app)
        #expect(desk.made.isEmpty)
        #expect(core.desktopYield.taken == Self.taken)
    }
}
