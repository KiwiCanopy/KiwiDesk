import Darwin

/// Where macOS's window-sharing picker stands for KiwiVision
/// (#3968); written only by `KiwiCore+VisionPicker`.
struct VisionPicker {
    /// Whether it was open at the last look: the plates stand down
    /// on every screen.
    var isOpen = false
    /// Whether a look is owed for a burst of window changes.
    var checkOwed = false
    /// The windows created since the last look.
    var created: Set<WindowID> = []
    /// The bundle id of each process the last look listed and could
    /// name.
    var bundles: [pid_t: String] = [:]
}
