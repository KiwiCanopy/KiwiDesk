import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A screen report that finds a setup no profile holds and no
/// default answers asks the New Screen Setup question, structure
/// only, and nothing else does (#3648, replacing #3646's notice).
@Suite("New Screen Setup ask (#3648)", .serialized)
@MainActor
struct NewScreenSetupAskTests {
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

    /// A core whose config the GUI manages, every ask recorded.
    private func makeCore(
        guiManaged: Bool = true,
        heard: Heard
    ) throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3648-ask-\(UUID().uuidString)")
        )
        if guiManaged {
            try core.guiConfigStore.save(GuiConfig())
            #expect(core.isGuiManaged)
        }
        core.onNewScreenSetup = { ask, announcing in
            heard.reports.append(ask)
            if announcing, let ask { heard.asks.append(ask) }
        }
        return core
    }

    /// A desk with no profile of the user's own asks nothing
    /// (#3644 ▸ newcomers ruling 2); the Standard runs.
    @Test("the first screen report with no profile asks nothing")
    func firstReportIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn]))
        #expect(heard.asks.isEmpty)
        #expect(core.profiles.currentName == nil)
        #expect(core.profiles.currentStandard != nil)
    }

    @Test("an unheld setup's first report asks, structure only")
    func firstReportAsks() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("pair")])
        heard.asks = []
        core.handle(.displaysChanged([builtIn]))
        #expect(heard.asks.map(\.screenCount) == [1])
        #expect(heard.asks.map(\.fingerprints) == [[builtIn.fingerprint]])
    }

    @Test("a settled count change asks for its count")
    func settledChangeAsks() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn]))
        core.execute("save_profile", args: [.string("solo")])
        heard.asks = []
        core.handle(.displaysChanged([builtIn, external]))
        #expect(heard.asks.map(\.screenCount) == [2])
    }

    @Test("a same-count re-report asks nothing")
    func reReportIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("pair")])
        heard.asks = []
        heard.reports = []
        core.handle(.displaysChanged([builtIn]))
        core.handle(.displaysChanged([builtIn]))
        #expect(heard.asks.count == 1)
        // The re-report still tells an open window its screens.
        #expect(heard.reports.count == 2)
    }

    /// A report that owes no ask says so, so an open window for
    /// screens no longer connected can close.
    @Test("a held setup reports no ask")
    func heldSetupReportsNil() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn]))
        core.execute("save_profile", args: [.string("solo")])
        core.handle(.displaysChanged([builtIn, external]))
        heard.reports = []
        core.handle(.displaysChanged([builtIn]))
        #expect(heard.reports.count == 1)
        #expect(heard.reports.first.map { $0 == nil } == true)
    }

    /// A desk that is only the Starter recomposes silently (#3644 ▸
    /// newcomers ruling 1); `StarterNewcomerAskTests` holds both
    /// sides.
    @Test("the Starter recomposed for a new count asks nothing")
    func starterRecomposeIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn]))
        core.seedFirstRunStarterProfile()
        heard.asks = []
        core.handle(.displaysChanged([builtIn, external]))
        #expect(core.profiles.currentStandard == StarterSetup.name)
        #expect(heard.asks.isEmpty)
    }

    @Test("a saved setup asks nothing")
    func savedSetupIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn]))
        core.execute("save_profile", args: [.string("solo")])
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("pair")])
        heard.asks = []
        core.handle(.displaysChanged([builtIn]))
        #expect(core.profiles.currentName == "solo")
        #expect(heard.asks.isEmpty)
    }

    @Test("the count's default loads without asking")
    func countDefaultIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("pair")])
        core.execute("set_default_profile", args: [.string("pair")])
        core.handle(.displaysChanged([builtIn]))
        heard.asks = []
        core.handle(.displaysChanged([builtIn, other]))
        #expect(core.profiles.currentName == "pair")
        #expect(heard.asks.isEmpty)
    }

    /// A default that loads records nothing: only a deliberate act
    /// moves last used (#3648).
    @Test("a count default's load leaves last used alone")
    func defaultLoadRecordsNothing() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("pair")])
        core.execute("set_default_profile", args: [.string("pair")])
        core.execute("save_profile", args: [.string("pair two")])
        #expect(core.profiles.lastProfile(count: 2)?.name == "pair two")
        core.handle(.displaysChanged([builtIn]))
        core.handle(.displaysChanged([builtIn, other]))
        #expect(core.profiles.currentName == "pair")
        #expect(core.profiles.lastProfile(count: 2)?.name == "pair two")
    }

    /// Later's preselection: the profile last used with that many
    /// screens runs for the session, claiming and recording nothing.
    @Test("the last used profile runs and is suggested, storing nothing")
    func lastUsedRunsUnstored() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("pair")])
        let pairID = try core.profiles.read(name: "pair").id
        #expect(core.profiles.lastProfile(count: 2)?.id == pairID)
        core.handle(.displaysChanged([builtIn]))
        heard.asks = []
        core.handle(.displaysChanged([builtIn, other]))
        #expect(heard.asks.map(\.suggested) == ["pair"])
        #expect(core.profiles.currentName == "pair")
        #expect(core.profiles.isDirty)
        let pair = try core.profiles.read(name: "pair")
        #expect(pair.set(matching: core.liveFingerprints) == nil)
        #expect(pair.monitorSets.count == 1)
        #expect(core.profiles.defaultProfile(count: 2) == nil)
        #expect(
            core.profileVerdict(activeBinding: nil).verdict
                == .lastUsed(name: "pair")
        )
    }

    @Test("a re-choice after a delete asks nothing")
    func deleteIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn]))
        core.execute("save_profile", args: [.string("solo")])
        heard.asks = []
        core.execute("delete_profile", args: [.string("solo")])
        #expect(core.profiles.currentName == nil)
        #expect(heard.asks.isEmpty)
    }

    @Test("a config the GUI does not manage asks nothing")
    func luaOwnedIsQuiet() throws {
        let heard = Heard()
        let core = try makeCore(guiManaged: false, heard: heard)
        core.handle(.displaysChanged([builtIn]))
        #expect(heard.asks.isEmpty)
    }

    /// Sitting A rulings 2 and 3: a binding's load asks only where
    /// neither it nor another profile holds these screens.
    @Test("a binding's load asks only for screens nobody holds")
    func boundAskRules() throws {
        let heard = Heard()
        let core = try makeCore(heard: heard)
        core.handle(.displaysChanged([builtIn, external]))
        core.execute("save_profile", args: [.string("desk")])
        core.handle(.displaysChanged([builtIn]))
        core.handle(.displaysChanged([builtIn, other]))
        let desk = try core.profiles.read(name: "desk")
        let live = core.liveFingerprints
        let ask = try #require(
            core.boundAsk(desk, desktop: 3, fingerprints: live)
        )
        #expect(ask.suggested == "desk")
        #expect(ask.boundDesktop == 3)
        let held = [builtIn, external].map(\.fingerprint)
        #expect(core.boundAsk(desk, desktop: 3, fingerprints: held) == nil)
        core.execute("save_profile", args: [.string("couch")])
        #expect(core.boundAsk(desk, desktop: 3, fingerprints: live) == nil)
    }
}

@MainActor
private final class Heard {
    var asks: [NewScreenSetup] = []
    var reports: [NewScreenSetup?] = []
}
