import Foundation

/// Assigns a whole app to a Desktop, the window move macOS 27.3 still
/// takes from another process (#3943). `AppDesktopMove` is its one
/// caller.
extension SkyLight {
    typealias ProcessAssignToSpaceFn =
        @convention(c) (ConnectionID, pid_t, SpaceID) -> Int32

    static let processAssignToSpaceSymbol = symbol(
        "SLSProcessAssignToSpace",
        as: ProcessAssignToSpaceFn.self
    )

    /// Whether the call resolved.
    static var assignsProcesses: Bool {
        connection != nil && processAssignToSpaceSymbol.function != nil
    }

    /// Sends every window of `pid` to `space`, or with 0 ends the
    /// assignment. True where macOS reported no error, which does not
    /// prove that a window moved.
    static func assignProcess(_ pid: pid_t, to space: SpaceID) -> Bool {
        guard let connection,
            let assign = processAssignToSpaceSymbol.function
        else { return false }
        return assign(connection, pid, space) == 0
    }
}
