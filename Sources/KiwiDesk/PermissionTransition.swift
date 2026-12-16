import KiwiDeskCore

/// What a change of the Accessibility grant asks of the app
/// (#3930). Tiling needs full access, so a per-app grant counts
/// as missing on both sides.
enum PermissionTransition: Equatable {
    case granted
    case lost
    /// Nothing and a per-app grant, in either direction.
    case stillMissing

    static func of(
        from old: AccessibilityAccess,
        to new: AccessibilityAccess
    ) -> PermissionTransition {
        if new.allowsManaging { return .granted }
        return old.allowsManaging ? .lost : .stillMissing
    }
}
