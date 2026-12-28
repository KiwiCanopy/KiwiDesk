import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The #3860 reporter's desk: a built-in screen and an LG beside it,
/// one profile for both setups. `Comms` is pinned to the built-in and
/// every other Space follows the main screen, unless `pins` says
/// otherwise.
@MainActor
struct ReplugDesk {
    /// Which of macOS's notifications lands first. Traced: the
    /// Desktop one, half a second ahead.
    enum Order: CaseIterable {
        case desktopFirst, screensFirst
        /// The Desktop one repeats, around the report and the settle.
        case repeated
        /// The Desktop one lands once the change has settled.
        case settledFirst
    }

    /// Where the Desktops are once the LG is back.
    enum Topology: CaseIterable {
        /// The LG is main and takes the Desktop the user is on; the
        /// built-in gets a new one. The traced case.
        case mainTakesDesktop
        /// The LG is main, on a Desktop of its own.
        case mainOwnDesktop
        /// The built-in stays main and keeps its Desktop.
        case secondary
    }

    let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1728, height: 1117)
    )
    let lg = Display(
        id: DisplayID(2),
        name: "LG",
        frame: CGRect(x: 1728, y: 0, width: 3440, height: 1440)
    )
    var topology = Topology.mainTakesDesktop
    /// "Displays have separate Spaces" off: one Desktop covers both
    /// screens and stays shown through the change.
    var shared = false
    /// The shared Desktop shown, of two.
    var current = 0
    /// The two-screen pins beside `Comms`.
    var pins: [String: String] = [:]
    var settings = TilingSettings()

    static let spaces = ["Code", "Docs", "Browse", "Comms"]
    private let mainID = PositionalDisplays.mainIDOverride
    private let desktops = (0..<3).map { _ in DesktopIdentity.mint() }

    func window(of space: String) -> WindowID {
        WindowID(UInt32(10 + (Self.spaces.firstIndex(of: space) ?? 90)))
    }

    /// The fingerprints in the order the profile numbers them.
    var both: [String] { [lg.fingerprint, builtIn.fingerprint] }

    /// On the built-in alone, in `space` with its window focused.
    func undocked(on space: String) throws -> KiwiCore {
        let core = makeAuthorityCore()
        core.desktopMemory.userSpaceVerdict = { _ in true }
        // After the factory, which pins the main screen itself. By
        // hand, since an await would let another suite reset the
        // process-wide overrides.
        core.timings.monitorSettleDelay = .seconds(60)
        connect(core, docked: false)
        let ids = Self.spaces.map { SpaceID($0) }
        var runtime = [SpaceID("Comms"): builtIn.fingerprint]
        for (name, key) in pins { runtime[SpaceID(name)] = key }
        try core.profiles.write(
            Profile(
                name: "Desk",
                monitorSets: [
                    MonitorSet(monitors: both),
                    MonitorSet(monitors: [builtIn.fingerprint]),
                ],
                spaceMonitorMap: ScreenOrder(both).storing(
                    runtime: runtime,
                    over: ScreenPins()
                ),
                spaces: ids,
                spaceModes: Dictionary(
                    uniqueKeysWithValues: ids.map { ($0, .bsp) }
                ),
                settings: settings
            )
        )
        core.handle(.displaysChanged([builtIn]))
        core.execute("load_profile", args: [.string("Desk")])
        for name in Self.spaces {
            let window = window(of: name)
            core.state.windows.upsert(
                ManagedWindow(id: window, pid: 1, appName: name)
            )
            core.state.workspaces.add(window, to: SpaceID(name))
            core.state.workspaces.focus(window, in: SpaceID(name))
        }
        core.handleDesktopChange()
        core.desktopMemory.seed(core.desktopMemory.topology.desktopSnapshot())
        core.handle(.displaysChanged([builtIn]))
        try go(core, to: space)
        return core
    }

    /// The user goes to `space` and its window.
    func go(_ core: KiwiCore, to space: String) throws {
        core.state.workspaces.activate(SpaceID(space))
        core.focusWindow(
            window(of: space),
            refocusRetile: false,
            warp: false
        )
        try #require(core.focusedWindowID == window(of: space))
    }

    func replug(
        _ core: KiwiCore,
        order: Order = .desktopFirst,
        during: () throws -> Void = {}
    ) throws {
        connect(core, docked: true)
        let screens = { core.handle(.displaysChanged([builtIn, lg])) }
        switch order {
        case .screensFirst:
            screens()
            core.handleDesktopChange()
        case .desktopFirst:
            core.handleDesktopChange()
            screens()
        case .repeated:
            core.handleDesktopChange()
            core.handleDesktopChange()
            screens()
            core.handleDesktopChange()
        case .settledFirst:
            screens()
        }
        try during()
        #expect(core.monitorSettlePending)
        core.settleMonitorChange()
        if order == .repeated || order == .settledFirst {
            core.handleDesktopChange()
        }
    }

    /// Traced: an unplug sends the display report alone.
    func unplug(_ core: KiwiCore) {
        connect(core, docked: false)
        core.handle(.displaysChanged([builtIn]))
        core.settleMonitorChange()
    }

    /// Points every machine read at the docked or undocked desk.
    func connect(_ core: KiwiCore, docked: Bool) {
        func desktop(_ index: Int, _ display: String) -> NativeSpace {
            authoritySpace(
                UInt64(50 + index),
                display: display,
                current: true,
                identity: desktops[index]
            )
        }
        core.desktopMemory.topology.pinnedActiveSpace =
            shared ? UInt64(50 + current) : nil
        core.desktopMemory.topology.pinnedSpaces =
            switch (docked, topology) {
            case _ where shared:
                (0..<2).map { index in
                    authoritySpace(
                        UInt64(50 + index),
                        display: "Main",
                        current: index == current,
                        identity: desktops[index]
                    )
                }
            case (false, _): [desktop(0, "UUID-B")]
            case (true, .mainTakesDesktop):
                [desktop(0, "UUID-LG"), desktop(1, "UUID-B")]
            case (true, .mainOwnDesktop):
                [desktop(2, "UUID-LG"), desktop(0, "UUID-B")]
            case (true, .secondary):
                [desktop(0, "UUID-B"), desktop(2, "UUID-LG")]
            }
        // macOS names no gone screen's UUID.
        core.desktopMemory.readDisplayUUID = { [builtIn] id in
            id == builtIn.id ? "UUID-B" : docked ? "UUID-LG" : nil
        }
        let lgMain = docked && topology != .secondary
        core.desktopMemory.topology.pinnedMainUUID =
            lgMain ? "UUID-LG" : "UUID-B"
        let main = lgMain ? lg.id : builtIn.id
        PositionalDisplays.mainIDOverride = { main }
    }

    func reset() {
        PositionalDisplays.mainIDOverride = mainID
    }
}
