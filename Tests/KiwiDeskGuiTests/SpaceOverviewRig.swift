import CoreGraphics
import KiwiDeskCore

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A desk for the Space overview's suites (#4528): Spaces of windows
/// beside one another on screens of 1000 by 800.
@MainActor
final class SpaceOverviewRig {
    struct Space {
        var id: SpaceID
        var windows: [UInt32]
        var isShown = false
        var mode = LayoutMode.bsp
        /// The windows the layout hides past the last shown one.
        var hidden: [UInt32] = []
        var fullScreen: [UInt32] = []
        /// Floats over the tiles, 100 points wide, at the left.
        var floats: [UInt32] = []
        /// Where they float, in the Space.
        var floatFrame = CGRect(x: 0, y: 0, width: 100, height: 100)
        /// Parked behind their cells' plates until asked for.
        var plated: Set<UInt32> = []
        /// How wide a window is; nil shares the Space among them.
        var width: CGFloat?
        /// The real windows that have another size than their place.
        var sizes: [UInt32: CGSize] = [:]
    }

    static let screen = CGSize(width: 1000, height: 800)

    /// One list per screen, the screens left to right.
    var desk: [[Space]]
    /// What the menu bar takes off every Space's top.
    var menuBar: CGFloat = 0
    var lineups: [DesktopOverview.Lineup] = []
    var moveLineups: [SpaceID: String] = [:]
    var refusal: OverviewMoveRefusal?
    var moves: [(WindowID, SpaceID)] = []
    var picks: [SpaceOverviewModel.Pick] = []
    var makesSpaces = true
    var newSpaceSymbol: String?
    var closes = 0
    var deadKeys = 0
    var spoken: [String] = []
    private(set) var model: SpaceOverviewModel!

    init(
        _ desk: [[Space]],
        names: Bool = true,
        still: Bool = true,
        lacksPictures: Bool = false
    ) {
        self.desk = desk
        var options = SpaceOverviewOptions()
        options.showsNames = names
        model = SpaceOverviewModel(
            doors: .init(
                overview: { [unowned self] in overview },
                desk: { [unowned self] in picture(of: $0, focusing: $1) },
                refusal: { [unowned self] _, _ in refusal },
                move: { [unowned self] in move($0, into: $1) },
                newSpace: { [unowned self] in made(beside: $0) },
                // Read as the view draws, which may outlast the rig.
                newSpaceSymbol: { [weak self] in self?.newSpaceSymbol }
            ),
            options: options,
            still: still,
            lacksPictures: lacksPictures
        )
        model.onPick = { [unowned self] in picks.append($0) }
        model.onClose = { [unowned self] in closes += 1 }
        model.onDeadKey = { [unowned self] in deadKeys += 1 }
        model.onAnnounce = { [unowned self] in spoken.append($0) }
    }

    func open() {
        model.open(
            on: desk.indices.map { (Self.display($0), Self.frame($0)) }
        )
    }

    static func display(_ index: Int) -> DisplayID {
        DisplayID(UInt32(index + 1))
    }

    static func frame(_ index: Int) -> CGRect {
        CGRect(
            origin: CGPoint(x: CGFloat(index) * screen.width, y: 0),
            size: screen
        )
    }

    var overview: DesktopOverview {
        DesktopOverview(
            screens: desk.indices.map { index in
                DesktopOverview.Screen(
                    display: Self.display(index),
                    name: "Screen \(index + 1)",
                    isMain: index == 0,
                    isHere: index == 0,
                    spaces: desk[index].map(line)
                )
            },
            yours: nil,
            lineups: lineups,
            moveLineups: moveLineups
        )
    }

    private func line(_ space: Space) -> DesktopOverview.SpaceLine {
        DesktopOverview.SpaceLine(
            space: space.id,
            mode: space.mode,
            isShown: space.isShown,
            marker: nil,
            windows: (space.windows + space.hidden + space.floats
                + space.fullScreen).map {
                    DesktopOverview.Window(
                        id: WindowID($0),
                        pid: pid_t($0),
                        app: "App \($0)",
                        title: "Window \($0)",
                        block: space.fullScreen.contains($0)
                            ? .fullScreen : nil
                    )
                },
            lastFocused: space.windows.first.map { WindowID($0) }
        )
    }

    /// The windows side by side. A hidden window asked for takes the
    /// last shown one's place, as the layout would bring it in.
    private func picture(
        of id: SpaceID,
        focusing focus: WindowID?
    ) -> SpaceDesk? {
        for (index, screen) in desk.enumerated() {
            guard let space = screen.first(where: { $0.id == id }) else {
                continue
            }
            var shown = space.windows
            var hidden = space.hidden
            if let focus, let place = hidden.firstIndex(of: focus.raw),
                let out = shown.popLast()
            {
                shown.append(hidden[place])
                hidden[place] = out
            }
            var bounds = Self.frame(index)
            bounds.origin.y += menuBar
            bounds.size.height -= menuBar
            let width =
                space.width ?? bounds.width / CGFloat(max(shown.count, 1))
            let windows = shown.enumerated().map {
                place,
                raw -> SpaceDesk.Window in
                let frame = CGRect(
                    x: bounds.minX + CGFloat(place) * width,
                    y: bounds.minY,
                    width: width,
                    height: bounds.height
                )
                let isPlate =
                    space.plated.contains(raw) && focus?.raw != raw
                return SpaceDesk.Window(
                    id: WindowID(raw),
                    place: isPlate ? .plate(frame) : .shown(frame),
                    floating: false,
                    size: space.sizes[raw] ?? frame.size,
                    focused: WindowID(raw) == focus
                )
            }
            let mark = shown.last.map {
                OverflowMark(
                    space: id,
                    anchor: WindowID($0),
                    end: .right,
                    windows: hidden.map { WindowID($0) },
                    bounds: bounds,
                    zoneOrigin: bounds.origin
                )
            }
            return SpaceDesk(
                space: id,
                bounds: bounds,
                windows: windows
                    + space.floats.map {
                        SpaceDesk.Window(
                            id: WindowID($0),
                            place: .shown(
                                CGRect(
                                    origin: CGPoint(
                                        x: bounds.minX + space.floatFrame.minX,
                                        y: bounds.minY + space.floatFrame.minY
                                    ),
                                    size: space.floatFrame.size
                                )
                            ),
                            floating: true,
                            size: space.floatFrame.size,
                            focused: false
                        )
                    }
                    + hidden.map {
                        SpaceDesk.Window(
                            id: WindowID($0),
                            place: .behind,
                            floating: false,
                            size: .zero,
                            focused: false
                        )
                    },
                marks: hidden.isEmpty || space.mode == .monocle
                    ? [] : [mark].compactMap { $0 }
            )
        }
        return nil
    }

    private func move(_ id: WindowID, into target: SpaceID) -> Bool {
        moves.append((id, target))
        for screen in desk.indices {
            for space in desk[screen].indices {
                desk[screen][space].windows.removeAll { $0 == id.raw }
                if desk[screen][space].id == target {
                    desk[screen][space].windows.append(id.raw)
                }
            }
        }
        return true
    }

    private func made(beside id: SpaceID) -> SpaceID? {
        guard makesSpaces else { return nil }
        for screen in desk.indices {
            guard let index = desk[screen].firstIndex(where: { $0.id == id })
            else { continue }
            desk[screen].insert(.init(id: "T1", windows: []), at: index + 1)
            return "T1"
        }
        return nil
    }

    /// Lets everything come to rest.
    func rest() {
        for _ in 0..<600 where model.step(1 / 60) {}
    }

    /// The middle of `id` as it is drawn, global.
    func middle(of id: UInt32) -> CGPoint? {
        guard let (column, index) = model.place(of: WindowID(id)),
            let drawn = column.spaces[index].drawn[WindowID(id)]
        else { return nil }
        let rect = column.geometry.rect(
            drawn,
            in: index,
            pan: column.spaces[index].pan.x
        )
        return CGPoint(
            x: rect.midX + column.frame.minX,
            y: rect.midY + column.frame.minY
        )
    }

    var selected: UInt32? { model.selection?.window?.raw }
    var space: SpaceID? { model.selection?.space }
}
