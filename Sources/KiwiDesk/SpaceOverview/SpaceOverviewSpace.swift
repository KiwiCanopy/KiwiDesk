import CoreGraphics
import KiwiDeskCore

/// One Space in the Space overview (#4528): Core's facts and what the
/// picture keeps between two readings of them.
@MainActor
final class SpaceOverviewSpace {
    let id: SpaceID
    private(set) var line: DesktopOverview.SpaceLine
    /// The Space's area on its screen, AX coordinates.
    private(set) var bounds: CGRect
    /// Back to front, the left-out ones last.
    private(set) var windows: [Window] = []
    private(set) var marks: [OverflowMark] = []
    /// The windows and the marks without the room made for a drop,
    /// while `windows` and `marks` are with it.
    private var resting: (windows: [Window], marks: [OverflowMark])?
    /// The window it is drawn focused on, which a search match or a
    /// step may have picked; nil draws it as it stands.
    private(set) var focus: WindowID?
    var bars = SpaceOverviewBars()

    /// The whole of it, from its top left as its windows are.
    var area: CGRect { CGRect(origin: .zero, size: bounds.size) }
    /// What its bars leave of `area`.
    var region: CGRect {
        (bars.shelf?.region ?? bounds)
            .offsetBy(dx: -bounds.minX, dy: -bounds.minY)
    }
    /// Where each window is drawn now, on its way to its frame.
    var drawn: [WindowID: CGRect] = [:]
    /// On their way between the hand and here, over other Spaces:
    /// never cut.
    var flying: Set<WindowID> = []
    /// How far its row is scrolled sideways, in the desk's points.
    var pan = SpaceOverviewMotion(0, response: 0.38, slack: 0.3)
    /// 0 as it is made, 1 once it has its place.
    var grow = SpaceOverviewMotion(1, response: 0.32)

    /// The gap before a full-screen window, in the desk's points: wide
    /// enough that it does not read as tiled here.
    let tailGap: CGFloat
    /// A full-screen window's width by its height: the whole screen's.
    let screenAspect: CGFloat

    init(
        line: DesktopOverview.SpaceLine,
        id: SpaceID,
        desk: SpaceDesk,
        tailGap: CGFloat,
        screenAspect: CGFloat
    ) {
        self.id = id
        self.screenAspect = screenAspect
        self.tailGap = tailGap
        self.line = line
        bounds = desk.bounds
        read(line: line, desk: desk, focus: nil)
        settle()
    }

    /// The window the ring takes as it comes here.
    var landing: WindowID? {
        focus ?? line.lastFocused.flatMap { window($0)?.id }
            ?? windows.last { $0.frame != nil }?.id
    }

    func window(_ id: WindowID) -> Window? {
        windows.first { $0.id == id }
    }

    /// The windows as the Space lists them, which Monocle steps.
    var listed: [WindowID] { line.windows.map(\.id) }

    /// The windows drawn inside the Space: no full-screen one.
    var inside: [Window] {
        windows.filter {
            switch $0.place {
            case .shown, .plate: true
            case .behind, .fullScreen: false
            }
        }
    }

    /// How many windows Monocle leaves out; its "+n" (#4528).
    var stackedBehind: Int {
        line.mode == .monocle
            ? windows.count { $0.place == .behind } : 0
    }

    /// Whether fingers scroll its row sideways.
    var scrollsSideways: Bool { reach.upperBound > reach.lowerBound }

    /// How far the row may pan: until its first or its last window
    /// stands in the middle, and not at all where none runs past.
    var reach: ClosedRange<Double> {
        let frames = windows.compactMap(\.frame)
            .sorted { $0.minX < $1.minX }
        guard let first = frames.first, let last = frames.last,
            first.minX < -1 || last.maxX > bounds.width + 1
        else { return 0...0 }
        let middle = bounds.width / 2
        let low = min(0, first.midX - middle)
        return low...max(0, low, last.midX - middle)
    }

    func read(
        line: DesktopOverview.SpaceLine,
        desk: SpaceDesk,
        focus: WindowID?
    ) {
        // Making room moved the row too, which is no new layout.
        let before = atRest.first { $0.id == focus }?.frame
        defer { if let before { keepStill(focus, from: before) } }
        self.line = line
        self.focus = focus
        resting = nil
        bounds = desk.bounds
        marks = desk.marks
        windows = Self.windows(of: desk, line.windows)
        appendFullScreen(line.windows.filter { $0.block == .fullScreen })
        forgetGone()
    }

    private func forgetGone() {
        let ids = Set(windows.map(\.id))
        drawn = drawn.filter { ids.contains($0.key) }
        flying.formIntersection(ids)
    }

    private static func windows(
        of desk: SpaceDesk,
        _ listed: [DesktopOverview.Window]
    ) -> [Window] {
        let infos = Dictionary(
            listed.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let origin = desk.bounds.origin
        func local(_ frame: CGRect) -> CGRect {
            frame.offsetBy(dx: -origin.x, dy: -origin.y)
        }
        return desk.windows.compactMap { window in
            guard let info = infos[window.id], info.block == nil else {
                return nil
            }
            let place: Window.Place =
                switch window.place {
                case .shown(let frame): .shown(local(frame))
                case .plate(let cell): .plate(local(cell))
                case .behind: .behind
                }
            return Window(
                info: info,
                place: place,
                isFloating: window.floating,
                size: window.size,
                flow: window.flow
            )
        }
    }

    // MARK: the room made for a drop

    /// The windows as the layout has them, without that room.
    var atRest: [Window] { resting?.windows ?? windows }
    var makesRoom: Bool { resting != nil }

    /// Shows `desk`, this Space after a drop of `arriving`, until
    /// `endPreview`. A Scrolling row stays where `still` is.
    func preview(_ desk: SpaceDesk, arriving: [Window], about still: WindowID?)
    {
        let rest = (windows: atRest, marks: resting?.marks ?? marks)
        var next = Self.windows(
            of: desk,
            line.windows + arriving.map(\.info)
        )
        if line.mode == .scrolling, let still,
            let before = rest.windows.first(where: { $0.id == still })?.frame,
            let now = next.first(where: { $0.id == still })?.frame
        {
            next = next.map {
                $0.moved(before.minX - now.minX, before.minY - now.minY)
            }
        }
        resting = rest
        windows = next
        appendFullScreen(
            rest.windows.map(\.info).filter { $0.block == .fullScreen }
        )
        marks = desk.marks
        forgetGone()
    }

    func endPreview() {
        guard let rest = resting else { return }
        resting = nil
        windows = rest.windows
        marks = rest.marks
        forgetGone()
    }

    /// A Scrolling row is laid out about its focused window: moves the
    /// row with its pan, so another focus moves nothing on screen.
    private func keepStill(_ id: WindowID?, from before: CGRect) {
        guard line.mode == .scrolling, let id,
            let now = window(id)?.frame, now.minX != before.minX
        else { return }
        let by = now.minX - before.minX
        pan.x += by
        pan.target += by
        for (id, frame) in drawn {
            drawn[id] = frame.offsetBy(dx: by, dy: 0)
        }
    }

    private func appendFullScreen(_ tail: [DesktopOverview.Window]) {
        var x = max(
            bounds.width,
            windows.compactMap(\.frame).map(\.maxX).max() ?? 0
        )
        for info in tail {
            let frame = CGRect(
                origin: CGPoint(x: x + tailGap, y: 0),
                size: CGSize(
                    width: bounds.height * screenAspect,
                    height: bounds.height
                )
            )
            windows.append(
                Window(
                    info: info,
                    place: .fullScreen(frame),
                    isFloating: false,
                    size: frame.size
                )
            )
            x = frame.maxX
        }
    }

    /// Puts every window at its frame at once.
    func settle() {
        for window in windows {
            drawn[window.id] = window.frame
        }
    }

    /// Moves the windows on by `dt`; whether any still moves.
    /// A `held` row is under the fingers.
    func step(_ dt: Double, still: Bool, held: Bool = false) -> Bool {
        var busy = held ? false : pan.step(dt, still: still)
        if grow.step(dt, still: still) { busy = true }
        let share = still ? 1 : 1 - exp(-dt * 16)
        for window in windows {
            guard let to = window.frame else {
                drawn[window.id] = nil
                continue
            }
            guard let from = drawn[window.id], from != to else {
                drawn[window.id] = to
                continue
            }
            let next = Self.mix(from, to, share)
            drawn[window.id] = next
            if next != to { busy = true }
        }
        flying = flying.filter { drawn[$0] != window($0)?.frame }
        return busy
    }

    private static func mix(
        _ from: CGRect,
        _ to: CGRect,
        _ share: Double
    ) -> CGRect {
        func near(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
            abs(a - b) < 0.5 ? b : a + (b - a) * share
        }
        return CGRect(
            x: near(from.minX, to.minX),
            y: near(from.minY, to.minY),
            width: near(from.width, to.width),
            height: near(from.height, to.height)
        )
    }
}
