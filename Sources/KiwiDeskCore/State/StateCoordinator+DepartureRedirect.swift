import Foundation

/// A departure re-filed under an explicit Desktop-move target
/// (#1150).
extension StateCoordinator {
    /// Re-files the departure the destroy fold just recorded under
    /// `space`, in the fold's own synchronous arm, before any
    /// reader. The slot record is retired, its rank meaning nothing
    /// outside the Space it was taken in. False, and a no-op, for
    /// anything but a `.departed` record.
    @discardableResult
    mutating func redirectDeparture(
        of id: WindowID,
        to space: SpaceID
    ) -> Bool {
        guard case .departed? = rememberedSpaces[id] else { return false }
        rememberedSpaces[id] = .departed(space)
        retireDepartureRecord(of: id)
        return true
    }
}
