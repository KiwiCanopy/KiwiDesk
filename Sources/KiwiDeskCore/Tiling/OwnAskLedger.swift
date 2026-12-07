import CoreGraphics

/// The size of each window's last OWN layout ask: one KiwiDesk made
/// itself — an arrival, a re-ask after a forget, a slot change, a
/// layout switch, an explicit apply (#3809). A user's resize, a
/// keyboard press or a drag, records none: its overlay keeps
/// leading the ask, bounce and pill included.
///
/// The overlays follow the window only while its live commanded
/// size is still that ask's (`TilingEngine.followsWindow`), so a
/// later write from any other door re-targets the window and the
/// overlay leads again; that is the safe direction.
struct OwnAskLedger {
    private var sizes: [WindowID: CGSize] = [:]
    /// Whether the pass now running is a user's resize; written
    /// only by `TilingEngine.asUserResize`.
    var userResizing = false

    /// Records the layout loop's ask for `id`.
    mutating func record(_ id: WindowID, size: CGSize) {
        sizes[id] = userResizing ? nil : size
    }

    /// Drops a gone window's entry.
    mutating func forget(_ id: WindowID) { sizes[id] = nil }

    /// Whether `commanded` is `id`'s last own ask, within
    /// `tolerance` per axis.
    func follows(_ id: WindowID, commanded: CGSize) -> Bool {
        guard let asked = sizes[id] else { return false }
        return abs(asked.width - commanded.width) <= Self.tolerance
            && abs(asked.height - commanded.height) <= Self.tolerance
    }

    /// One point: an issued size reaches the animation and the
    /// instant ledger unrounded, so this only absorbs float noise.
    static let tolerance: CGFloat = 1
}
