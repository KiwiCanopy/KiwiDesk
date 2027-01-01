import Foundation

extension KiwiCore {
    /// `read` while `probe` stands for the live state (#4528). The
    /// state, the session's sizes and Monocle's shown members are put
    /// back before it returns, and nothing is logged meanwhile;
    /// `read` writes nothing else, and draws and sends nothing
    /// (`SpaceOverviewSeamTests`).
    func onProbe<Value>(
        _ probe: StateCoordinator,
        _ read: () -> Value
    ) -> Value {
        let live = state
        let sizes = desktopMemory.sessionRatios
        let members = tiler.monocleShownMembers
        let log = onLog
        onLog = { _ in }
        state = probe
        defer {
            state = live
            desktopMemory.sessionRatios = sizes
            tiler.monocleShownMembers = members
            onLog = log
        }
        return read()
    }
}
