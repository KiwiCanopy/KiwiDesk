import CoreGraphics
import KiwiDeskCore

/// One screen's Spaces in the Space overview (#4528), and where its
/// stack stands.
@MainActor
final class SpaceOverviewColumn {
    let display: DisplayID
    /// The screen, AX coordinates.
    let frame: CGRect
    var spaces: [SpaceOverviewSpace] = []
    /// On a split screen, the words over each area's first Space.
    var areas: [SpaceID: DesktopOverview.Area] = [:]
    /// The Space in the middle, between two of them mid-scroll.
    var offset = SpaceOverviewMotion(0)
    /// 1 where the Space at `zoomed` fills its area.
    var zoom = SpaceOverviewMotion(0, response: 0.3, slack: 0.001)
    var zoomed: Int {
        get { zoomedSpace.flatMap(index) ?? 0 }
        set { zoomedSpace = spaces[newValue].id }
    }
    /// By its ID, since a reload can move it.
    private var zoomedSpace: SpaceID?
    var height: CGFloat
    var gap: CGFloat

    init(display: DisplayID, frame: CGRect, height: CGFloat, gap: CGFloat) {
        self.display = display
        self.frame = frame
        self.height = height
        self.gap = gap
    }

    var geometry: SpaceOverviewGeometry {
        SpaceOverviewGeometry(
            screen: frame.size,
            slots: spaces.map { space in
                .init(
                    area: space.bounds.offsetBy(
                        dx: -frame.minX,
                        dy: -frame.minY
                    ),
                    grow: space.grow.x
                )
            },
            height: height,
            gap: gap,
            offset: SpaceOverviewMotion.banded(
                offset.x,
                top: Double(max(spaces.count - 1, 0))
            ),
            zoom: zoom.x,
            zoomed: zoomed
        )
    }

    /// The Space the stack rests on, or is on its way to.
    var middle: Int { clamped(Int(offset.target.rounded())) }

    func clamped(_ index: Int) -> Int {
        min(max(index, 0), max(spaces.count - 1, 0))
    }

    func index(of id: SpaceID) -> Int? {
        spaces.firstIndex { $0.id == id }
    }

    func center(_ index: Int) {
        offset.target = Double(clamped(index))
    }

    /// A Space's row slid by the least that shows all of `id`, a
    /// full-screen window past the last tile; back for any other.
    func reveal(_ id: WindowID?, in space: SpaceOverviewSpace) {
        guard let window = id.flatMap(space.window),
            case .fullScreen(let frame) = window.place
        else {
            space.pan.target = 0
            return
        }
        let side =
            (self.frame.width / geometry.scale - space.bounds.width) / 2
        space.pan.target = max(
            0,
            frame.maxX + space.tailGap - space.bounds.width - side
        )
    }

    /// The Space and the window at `point`, from the screen's top left.
    func hit(_ point: CGPoint) -> (space: Int, window: WindowID?)? {
        let geometry = geometry
        for (index, space) in spaces.enumerated() {
            let area = geometry.rect(index)
            let top = space.windows.last { window in
                space.drawn[window.id].map {
                    geometry.cut($0, in: index, pan: space.pan.x)
                        .contains(point)
                } ?? false
            }
            if let top { return (index, top.id) }
            if area.contains(point) { return (index, nil) }
        }
        return nil
    }

    /// Whether a cell plate or a bar here writes a window's title.
    var writesTitles: Bool {
        spaces.contains {
            $0.bars.namesWindow
                || $0.windows.contains(where: \.isPlate)
        }
    }

    /// Moves on by `dt`; whether anything still moves.
    func step(_ dt: Double, still: Bool, held: Bool) -> Bool {
        var busy = held
        if !held, offset.step(dt, still: still) { busy = true }
        if zoom.step(dt, still: still) { busy = true }
        for space in spaces where space.step(dt, still: still, held: held) {
            busy = true
        }
        return busy
    }
}
