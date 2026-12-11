@testable import KiwiDeskCore

extension StateCoordinator {
    /// A genuine close: the destroy fold, then the two calls the gone
    /// handler's `.closed` verdict makes (`KiwiCore.handleWindowGone`).
    /// A bare `.windowDestroyed` is a departure (#3846);
    /// `KeptIntentTests` ▸ `closeFiles` holds the production order.
    mutating func close(_ id: WindowID) {
        apply(.windowDestroyed(id, wasMinimized: false))
        rememberClosedDeparture(id)
        forgetFloatMemory(of: id)
    }
}
