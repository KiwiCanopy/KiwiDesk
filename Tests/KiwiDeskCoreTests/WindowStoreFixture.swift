import CoreGraphics
import Foundation

@testable import KiwiDeskCore

/// One entry naming `id` in every window-keyed store of
/// `StateCoordinator`, shared by the re-key parity suite (#308) and
/// the door register (#4001): a new store joins here once.
extension StateCoordinator {
    mutating func seedWindowStores(_ id: WindowID, pid: pid_t) {
        let rect = CGRect(x: 1, y: 2, width: 300, height: 400)
        setFloating(id, true)
        crossSession.placed.insert(id)
        remember(id, in: SpaceID(1))
        screenChangePlacements[id] = .init(on: DisplayID(1))
        restoredFrames[id] = .init(frame: rect)
        stickyReachOverrides[id] = true
        floatFrames[id] = .init(pid: pid, frame: rect)
        floatAspects[id] = .init(pid: pid, ratio: 1.5)
        tiledOverRule[id] = pid
        maximizedFloatReturn[id] = .init(pid: pid, frame: rect)
        keptIntents[id] = .init(pid: pid, parked: .init(floating: true))
        departedSlots[id] = .init(rank: 0)
        closedDepartures.insert(id)
        departedOwners[id] = .init(
            pid: pid,
            app: "Hidden",
            bundleID: nil,
            kind: .hidden
        )
        unjudgedFilings.insert(id)
        titledRulePending[id] = Date(timeIntervalSince1970: 1)
        focusRecency[id] = .init(pid: pid, tick: 1)
        visionFill.drawn.insert(id)
        awayWindows[id] = AwayWindow(
            id: id,
            pid: pid,
            appName: "Away",
            appBundleID: nil,
            nativeSpace: 4
        )
        profilePartitioning.record(
            [Space(id: SpaceID(1), windows: [id])],
            as: .profile("Other")
        )
    }
}
