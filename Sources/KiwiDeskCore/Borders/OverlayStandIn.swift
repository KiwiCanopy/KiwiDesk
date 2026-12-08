import CoreGraphics

/// A cell plate standing in for a window an overlay follows
/// (#3814): the frame the overlay rides, and the plate panel's
/// window number a mark stacks above, nil while it has none.
struct OverlayStandIn: Equatable {
    let frame: CGRect
    let panel: Int?
}
