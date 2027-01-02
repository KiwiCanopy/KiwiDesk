import AppKit
import KiwiDeskCore

/// What the Space overview shows and does (#4528), one for every
/// screen, without a view: a test drives it with a clock of its own.
/// Points are global AX coordinates, since a drag crosses screens.
@MainActor
final class SpaceOverviewModel {
    /// Core's answers, each asked at the act.
    struct Doors {
        var overview: () -> DesktopOverview
        var desk: (SpaceID, WindowID?) -> SpaceDesk?
        /// The bars a Space shows at rest.
        var shelf: (SpaceID) -> SpaceShelf? = { _ in nil }
        /// One of them as drawn for a screen, an old one where it is
        /// the same.
        var picture:
            (SpaceShelf, Int, DisplayID, [SpaceShelfPicture])
                -> SpaceShelfPicture? = { _, _, _, _ in nil }
        /// What a drop of a window does at a place of a Space, or in
        /// it for none.
        var landing:
            (WindowID, KiwiCore.OverviewSlot?, SpaceID)
                -> KiwiCore.OverviewLanding = { _, _, _ in .gone }
        /// The Space after that drop, focused on the last.
        var preview:
            ([WindowID], KiwiCore.OverviewSlot?, SpaceID, WindowID?)
                -> SpaceDesk? = { _, _, _, _ in nil }
        /// Those that did not go.
        var drop:
            ([WindowID], KiwiCore.OverviewSlot?, SpaceID)
                -> [KiwiCore.OverviewDropFailure] = { _, _, _ in [] }
        var swapRefusal: (WindowID, WindowID) -> JumpSwapBlock? = { _, _ in
            nil
        }
        /// Whether the two traded places.
        var swap: (WindowID, WindowID) -> Bool = { _, _ in false }
        /// The Space made behind the one given.
        var newSpace: (SpaceID) -> SpaceID? = { _ in nil }
        /// The marker a new Space would carry, nil for none.
        var newSpaceSymbol: () -> String? = { nil }
    }

    struct Selection: Equatable {
        var display: DisplayID
        var space: SpaceID
        /// Nil for a Space with nothing to select in it.
        var window: WindowID?
    }

    /// What a pick goes to.
    struct Pick: Equatable {
        let selection: Selection
        /// The lineup shown with it, nil for the Space alone.
        let lineup: String?
    }

    let doors: Doors
    let options: SpaceOverviewOptions
    /// Read once per opening; nothing moves by itself then.
    let still: Bool
    private(set) var overview = DesktopOverview(screens: [], yours: nil)
    private(set) var columns: [SpaceOverviewColumn] = []
    var selection: Selection?
    var hover: WindowID?
    var query = ""
    var matches: [WindowID] = []
    var lift: SpaceOverviewLift?
    /// The windows picked up by key or ⌘-click.
    var carry = WindowCarry()
    /// Seconds the selection has stood as the carry's target.
    var carryRested = 0.0
    var carryRoom: CarryRoom?
    /// The last place asked about, until the next reading.
    var carryAsked: CarryTarget?
    var fingers = SpaceOverviewFingers()
    var opener = OpenerModifiers()
    /// Closed: the views that still fade take no act.
    private(set) var isOver = false
    /// ⇧⌥⌘⌃ down now that are not the opener's.
    var modifiers: NSEvent.ModifierFlags = []
    /// All of them down now, the opener's too.
    var held: NSEvent.ModifierFlags = []
    /// Why the last drop did not move, until the next act.
    var refusal: String?

    /// The blurred ground's and the names' share of the opening.
    var ground = SpaceOverviewFade(1)
    var chrome = SpaceOverviewFade(1)

    /// ⌘Q, ⌘H, ⌘W and ⌘M under way.
    var acts = JumpActs()
    var actDoors = JumpActDoors()

    var onPick: (Pick) -> Void = { _ in }
    var onClose: () -> Void = {}
    /// The way to macOS's permission for window pictures.
    var onPictures: () -> Void = {}
    /// Whether that way is needed: the windows are panels.
    let lacksPictures: Bool
    /// A key or a drop that does nothing.
    var onDeadKey: () -> Void = {}
    var onAnnounce: (String) -> Void = { _ in }
    /// Something changed: draw, and keep drawing while it moves.
    var onChange: () -> Void = {}

    init(
        doors: Doors,
        options: SpaceOverviewOptions,
        still: Bool,
        lacksPictures: Bool = false
    ) {
        self.doors = doors
        self.options = options
        self.still = still
        self.lacksPictures = lacksPictures
    }

    // MARK: reading

    /// The first reading: `screens` gives each connected screen's
    /// frame, AX coordinates, in the order they stand.
    func open(on screens: [(display: DisplayID, frame: CGRect)]) {
        columns = screens.map { screen in
            SpaceOverviewColumn(
                display: screen.display,
                frame: screen.frame,
                height: options.height(on: screen.frame.height),
                gap: options.gap
            )
        }
        take(doors.overview())
        for column in columns {
            let shown = overview.screens
                .first { $0.display == column.display }
            let line = shown?.landingLine ?? 0
            let id = shown.flatMap {
                $0.spaces.indices.contains(line)
                    ? $0.spaces[line].space : nil
            }
            let index = id.flatMap(column.index) ?? 0
            column.offset.jump(to: Double(index))
            if !column.spaces.isEmpty { column.zoomed = index }
        }
        let here =
            overview.screens.first(where: \.isHere)
            .flatMap { screen in
                columns.first { $0.display == screen.display }
            } ?? columns.first
        if let here { land(on: here.middle, in: here) }
    }

    /// The overview closes: a window in the hand stays where it was.
    func end() {
        isOver = true
        lift = nil
        carry.cancel()
        carryRoom = nil
        for space in columns.flatMap(\.spaces) { space.endPreview() }
        onPick = { _ in }
        onClose = {}
        onPictures = {}
        onDeadKey = {}
        onAnnounce = { _ in }
        onChange = {}
    }

    /// Reads the desk again, and asks again for what the hand holds.
    /// `quiet` where the caller selects, and speaks, right after.
    func reload(quiet: Bool = false) {
        let stood = placedRects()
        let goes = carryAnswer.landing
        let centred = columns.map { column in
            (
                index: column.middle,
                id: column.spaces.indices.contains(column.middle)
                    ? column.spaces[column.middle].id : nil
            )
        }
        take(doors.overview())
        for (column, before) in zip(columns, centred) {
            guard let id = before.id, let index = column.index(of: id) else {
                column.center(column.middle)
                continue
            }
            // The Space in the middle stays there.
            let by = Double(index - before.index)
            column.offset.x += by
            column.offset.target += by
        }
        if !query.isEmpty { matches = found() }
        carryRoom = nil
        let selected = selection
        settleSelection()
        // Spoken, or a second ⌘W would close a window unheard.
        if !quiet, selection != selected,
            let words = SpaceOverviewText.spoken(self)
        {
            onAnnounce(words)
        }
        reholdLift(from: stood)
        reholdCarry(goes, from: stood)
        onChange()
    }

    private func take(_ next: DesktopOverview) {
        overview = next
        let known = Dictionary(
            columns.flatMap(\.spaces).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for column in columns {
            let screen = next.screens.first { $0.display == column.display }
            column.spaces = (screen?.spaces ?? []).compactMap {
                read($0, known: known, in: column)
            }
            column.areas = [:]
            for area in screen?.areas ?? [] {
                guard let first = area.lines.first,
                    let id = screen?.spaces[first].space
                else { continue }
                column.areas[id] = area
            }
        }
    }

    private func read(
        _ line: DesktopOverview.SpaceLine,
        known: [SpaceID: SpaceOverviewSpace],
        in column: SpaceOverviewColumn
    ) -> SpaceOverviewSpace? {
        guard let id = line.space else { return nil }
        let focus = known[id]?.focus.flatMap { focus in
            line.windows.contains { $0.id == focus } ? focus : nil
        }
        guard let desk = doors.desk(id, focus) else { return nil }
        if let space = known[id] {
            space.read(line: line, desk: desk, focus: focus)
            space.bars.owe()
            return space
        }
        return SpaceOverviewSpace(
            line: line,
            id: id,
            desk: desk,
            tailGap: SpaceOverviewGeometry.plainGap
                * desk.bounds.height / max(column.height, 1),
            screenAspect: column.frame.width / max(column.frame.height, 1)
        )
    }

    // MARK: selecting

    /// Selects `id` and draws its Space as it would look with it
    /// focused; `centring` brings the Space to the middle, `quiet`
    /// leaves the speaking to the caller.
    func select(
        _ id: WindowID?,
        in index: Int,
        of column: SpaceOverviewColumn,
        centring: Bool = true,
        quiet: Bool = false
    ) {
        guard column.spaces.indices.contains(index) else { return }
        closeCarryRoom()
        let space = column.spaces[index]
        let changed =
            selection?.window != id || selection?.space != space.id
        selection = Selection(
            display: column.display,
            space: space.id,
            window: id
        )
        // A plate opens for the window selected, its own last one too.
        if let id,
            space.landing != id || space.focus != nil
                || space.window(id)?.isPlate == true,
            let desk = doors.desk(space.id, id)
        {
            space.read(line: space.line, desk: desk, focus: id)
        }
        column.reveal(id, in: space)
        if centring { column.center(index) }
        if changed {
            clearLine()
            if !quiet, let words = SpaceOverviewText.spoken(self) {
                onAnnounce(words)
            }
        }
        onChange()
    }

    /// Selects a Space as it stands: on its own last window.
    func land(
        on index: Int,
        in column: SpaceOverviewColumn,
        centring: Bool = true,
        quiet: Bool = false
    ) {
        guard column.spaces.indices.contains(index) else { return }
        select(
            column.spaces[index].landing,
            in: index,
            of: column,
            centring: centring,
            quiet: quiet
        )
    }

    // MARK: time

    /// Moves everything on by `dt`; whether anything still moves.
    func step(_ dt: Double) -> Bool {
        let scrolls = stepDragScroll(dt) || scrollsUnderHand
        var busy = stepLift(dt, scrolls: scrolls)
        if stepCarry(dt) { busy = true }
        if ground.step(dt) { busy = true }
        if chrome.step(dt) { busy = true }
        for column in columns {
            let held = fingers.isTouching(column.display)
            if column.step(dt, still: still, held: held) { busy = true }
        }
        // By where that step left them: without motion a row is there
        // at once, and no later step asks again.
        if scrolls { retarget() }
        return busy
    }
}
