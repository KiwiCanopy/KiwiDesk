import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Desktop switch cue (#2142): owed only by KiwiDesk's own
/// switch, paid by the switch handler once the target is shown,
/// carrying the number across screens (#3103), the screen's dots
/// and a profile only where one loaded. Over the #888 fixture:
/// Desktops 1–2 on `UUID-A` (ids 10, 11), 3–4 on `UUID-B` (ids 20,
/// 21).
@Suite("Desktop switch cue (#2142)", .serialized)
@MainActor
struct DesktopSwitchCueTests {
    private let at = Date(timeIntervalSince1970: 1000)

    private func owed(
        _ space: SkyLight.SpaceID,
        on uuid: String,
        at time: Date? = nil
    ) -> DesktopCueLedger.Owed {
        .init(displayUUID: uuid, space: space, at: time ?? at)
    }

    @Test("a second screen's Desktop takes the count across screens")
    func numberAcrossScreensLocalDots() {
        defer { resetAuthorityOverrides() }
        let snapshot = authoritySnapshot(mainCurrent: 10, secondaryCurrent: 21)
        let verdict = DesktopCueLedger.verdict(
            for: owed(21, on: "UUID-B"),
            in: snapshot,
            display: DisplayID(2),
            loadedProfile: "Work",
            now: at.addingTimeInterval(0.2)
        )
        #expect(
            verdict
                == .settled(
                    DesktopSwitchCue(
                        display: DisplayID(2),
                        number: 4,
                        total: 4,
                        position: 2,
                        count: 2,
                        loadedProfile: "Work"
                    )
                )
        )
    }

    /// The three other arms: waiting before the target shows,
    /// settled with nothing past the bound or on an unnamed screen.
    @Test("a debt waits for its landing and settles empty otherwise")
    func verdictArms() {
        defer { resetAuthorityOverrides() }
        let notYet = authoritySnapshot(mainCurrent: 10)
        #expect(
            DesktopCueLedger.verdict(
                for: owed(11, on: "UUID-A"),
                in: notYet,
                display: DisplayID(1),
                loadedProfile: nil,
                now: at
            ) == .waiting
        )
        let shown = authoritySnapshot(mainCurrent: 11)
        let late = at.addingTimeInterval(DesktopCueLedger.bound + 0.1)
        #expect(
            DesktopCueLedger.verdict(
                for: owed(11, on: "UUID-A"),
                in: notYet,
                display: DisplayID(1),
                loadedProfile: nil,
                now: late
            ) == .settled(nil)
        )
        #expect(
            DesktopCueLedger.verdict(
                for: owed(11, on: "UUID-A"),
                in: shown,
                display: nil,
                loadedProfile: nil,
                now: at
            ) == .settled(nil)
        )
    }

    // MARK: - Through the switch and the handler

    private func makeCore() -> KiwiCore {
        DesktopVerbBridge.reset()
        WMBridge.classResolverOverride = { desktopVerbBridgeClasses[$0] }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        core.wallClock = { self.at }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "Main",
                frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
            )
        )
        return core
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
        resetAuthorityOverrides()
    }

    /// Lands the switch the bridge accepted, as the OS
    /// notification does.
    private func land(_ core: KiwiCore, mainOn space: UInt64) {
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: space,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = space
        core.handleDesktopChange()
    }

    @Test("focus_desktop owes the cue and its landing pays it once")
    func ownSwitchPays() {
        let core = makeCore()
        defer { teardown() }
        var shown: [DesktopSwitchCue] = []
        core.desktopCue.onCue = { shown.append($0) }
        #expect(core.execute("focus_desktop", args: [.number(2)]).isSuccess)
        #expect(core.desktopCue.owed != nil)
        land(core, mainOn: 11)
        #expect(
            shown == [
                DesktopSwitchCue(
                    display: DisplayID(1),
                    number: 2,
                    total: 4,
                    position: 2,
                    count: 2,
                    loadedProfile: nil
                )
            ]
        )
        #expect(core.desktopCue.owed == nil)
        land(core, mainOn: 10)
        #expect(shown.count == 1)
    }

    @Test("a gesture switch owes nothing")
    func gestureShowsNothing() {
        let core = makeCore()
        defer { teardown() }
        var shown = 0
        core.desktopCue.onCue = { _ in shown += 1 }
        land(core, mainOn: 11)
        #expect(shown == 0)
    }

    @Test("switched off, the landing still settles the debt")
    func offSettlesSilently() {
        let core = makeCore()
        defer { teardown() }
        var shown = 0
        core.desktopCue.onCue = { _ in shown += 1 }
        #expect(
            core.execute("set_desktop_cue", args: [.bool(false)])
                .isSuccess
        )
        #expect(core.appWide.desktopCue == false)
        core.execute("focus_desktop", args: [.number(2)])
        land(core, mainOn: 11)
        #expect(shown == 0)
        #expect(core.desktopCue.owed == nil)
        #expect(
            !core.execute("set_desktop_cue", args: [.string("no")])
                .isSuccess
        )
    }

    @Test("a switch confirmed past the bound shows nothing")
    func lateLandingShowsNothing() {
        let core = makeCore()
        defer { teardown() }
        var shown = 0
        core.desktopCue.onCue = { _ in shown += 1 }
        core.execute("focus_desktop", args: [.number(2)])
        core.wallClock = {
            self.at.addingTimeInterval(DesktopCueLedger.bound + 0.1)
        }
        land(core, mainOn: 11)
        #expect(shown == 0)
        #expect(core.desktopCue.owed == nil)
    }

    /// Shared mode: every Desktop sits on one managed-display
    /// identifier no screen answers to, so the cue takes the main
    /// screen.
    @Test("a shared Desktop draws on the main screen")
    func sharedModeDrawsOnMain() {
        let core = makeCore()
        defer { teardown() }
        let shared = [10, 11].map { id in
            NativeSpace(
                id: UInt64(id),
                displayUUID: "Main",
                isCurrent: id == 11
            )
        }
        core.desktopMemory.topology.pinnedSpaces = shared
        let snapshot = core.desktopMemory.topology.desktopSnapshot()
        #expect(core.cueDisplay("Main", in: snapshot) == DisplayID(1))
        // The control: with each screen's own Desktops, an
        // identifier no screen answers to names none.
        let split = authoritySnapshot(core, mainCurrent: 11)
        #expect(core.cueDisplay("Main", in: split) == nil)
    }

    /// The payer takes the shared-mode screen too: a switch in
    /// shared mode lands its plate on the main screen.
    @Test("a shared-mode switch draws on the main screen")
    func sharedModeSwitchPays() {
        let core = makeCore()
        defer { teardown() }
        func shared(current: UInt64) -> [NativeSpace] {
            [10, 11].map {
                NativeSpace(
                    id: $0,
                    displayUUID: "Main",
                    isCurrent: $0 == current
                )
            }
        }
        core.desktopMemory.topology.pinnedSpaces = shared(current: 10)
        var shown: [DesktopSwitchCue] = []
        core.desktopCue.onCue = { shown.append($0) }
        #expect(core.execute("focus_desktop", args: [.number(2)]).isSuccess)
        core.desktopMemory.topology.pinnedSpaces = shared(current: 11)
        core.desktopMemory.topology.pinnedActiveSpace = 11
        core.handleDesktopChange()
        #expect(shown.map(\.display) == [DisplayID(1)])
    }

    // MARK: - Stored shape

    @Test("gui.json carries desktop.cue, and its absence reads on")
    func storedShape() throws {
        var config = GuiConfig()
        var value = AppWideSettings()
        value.desktopCue = false
        config.appWide = value
        let data = try JSONEncoder().encode(config)
        let root = try #require(
            try JSONSerialization.jsonObject(with: data)
                as? [String: Any]
        )
        let group = try #require(root["desktop"] as? [String: Any])
        #expect(group["cue"] as? Bool == false)
        let back = try JSONDecoder().decode(GuiConfig.self, from: data)
        #expect(back.appWide?.desktopCue == false)
        var older = root
        older["desktop"] = nil
        let legacy = try JSONDecoder().decode(
            GuiConfig.self,
            from: JSONSerialization.data(withJSONObject: older)
        )
        #expect(legacy.appWide?.desktopCue == true)
    }
}
