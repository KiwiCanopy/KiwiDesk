import CoreGraphics

/// The bars one Space shows at rest, as the Space overview draws them
/// (#4528): a value, so an unchanged one draws nothing again.
@MainActor
public struct SpaceShelf: Equatable {
    /// The rect the bars are placed in, AX: `SpaceDesk.bounds`.
    public let bounds: CGRect
    let shelves: [HostedShelfView.Shelf]

    /// `bounds` without the strips, where a mark covers no bar.
    public var region: CGRect {
        shelves.reduce(bounds) { region, shelf in
            var region = region
            let strip = shelf.strip
            switch shelf.edge {
            case .top:
                let top = min(max(region.minY, strip.maxY), region.maxY)
                region.size.height = region.maxY - top
                region.origin.y = top
            case .bottom:
                region.size.height = max(
                    0,
                    min(region.maxY, strip.minY) - region.minY
                )
            case .left:
                let left = min(max(region.minX, strip.maxX), region.maxX)
                region.size.width = region.maxX - left
                region.origin.x = left
            case .right:
                region.size.width = max(
                    0,
                    min(region.maxX, strip.minX) - region.minX
                )
            }
            return region
        }
    }

    /// Whether a bar may write a window's title, which changes with no
    /// other event.
    public var namesWindow: Bool {
        shelves.contains { $0.app != nil || $0.space?.frontApp != nil }
    }
}
