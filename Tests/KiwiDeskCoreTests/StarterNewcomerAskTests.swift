import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A desk that is only the Starter gets no New Screen Setup ask:
/// the Starter recomposes silently until the user saves a profile
/// of their own (#3644 ▸ newcomers rulings 1, 2 and 5).
@Suite("Starter newcomer ask (#3644)", .serialized)
@MainActor
struct StarterNewcomerAskTests {
    private let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    private let external = Display(
        id: DisplayID(2),
        name: "EXTERNAL",
        frame: CGRect(x: 1440, y: 0, width: 2560, height: 1440)
    )
    private let other = Display(
        id: DisplayID(3),
        name: "OTHER",
        frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    )

    /// A GUI-managed core seeded onto the Starter on one screen,
    /// every ask recorded.
    private func seeded(_ heard: Heard) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-3644-newcomer-\(UUID().uuidString)"
                )
        )
        try core.guiConfigStore.save(GuiConfig())
        core.onNewScreenSetup = { ask, announcing in
            if announcing, let ask { heard.asks.append(ask) }
        }
        core.handle(.displaysChanged([builtIn]))
        core.seedFirstRunStarterProfile()
        #expect(core.profiles.activeIsStarterSetup)
        heard.asks = []
        return core
    }

    @Test("a newcomer's count change recomposes and asks nothing")
    func newcomerIsQuiet() throws {
        let heard = Heard()
        let core = try seeded(heard)
        #expect(!core.profiles.hasOwnProfile)
        core.handle(.displaysChanged([builtIn, external]))
        #expect(core.profiles.currentStandard == StarterSetup.name)
        #expect(heard.asks.isEmpty)
    }

    /// The control: the same change asks once the user saved one.
    @Test("the first saved profile starts the ask")
    func firstSaveAsks() throws {
        let heard = Heard()
        let core = try seeded(heard)
        core.handle(.displaysChanged([builtIn, external]))
        let saved = core.execute("save_profile", args: [.string("Mine")])
        #expect(saved.isSuccess)
        #expect(core.profiles.hasOwnProfile)
        heard.asks = []
        core.handle(.displaysChanged([builtIn, external, other]))
        #expect(heard.asks.map(\.screenCount) == [3])
    }

    /// A newcomer who loaded the Starter at a count has a
    /// preselection there, and still gets no ask.
    @Test("a preselected Starter asks a newcomer nothing")
    func preselectedStarterIsQuiet() throws {
        let heard = Heard()
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-3644-preselect-\(UUID().uuidString)"
                )
        )
        try core.guiConfigStore.save(GuiConfig())
        core.onNewScreenSetup = { ask, announcing in
            if announcing, let ask { heard.asks.append(ask) }
        }
        core.handle(.displaysChanged([builtIn, external]))
        core.seedFirstRunStarterProfile()
        let starter = try #require(core.profiles.currentName)
        let load = core.execute("load_profile", args: [.string(starter)])
        #expect(load.isSuccess)
        core.handle(.displaysChanged([builtIn]))
        heard.asks = []
        core.handle(.displaysChanged([builtIn, other]))
        #expect(core.preselectedProfile(count: 2) != nil)
        #expect(heard.asks.isEmpty)
    }
}

private final class Heard {
    var asks: [NewScreenSetup] = []
}
