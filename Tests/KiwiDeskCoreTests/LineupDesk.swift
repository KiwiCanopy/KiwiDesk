import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// One screen split side by side for `focus_space_or_lineup_last`
/// (#3821): Spaces 1, 4 and 5 left, 2, 3 and 6 right, and with
/// `third` 7 and 8 in a third area; 1, 2 and 7 shown, 1 focused.
/// Project is 1·2 and Mail 4·3; `mailFocus` gives Mail the left
/// area's focus cell.
@MainActor
struct LineupDesk {
    static let verb = "focus_space_or_lineup_last"

    let core: KiwiCore
    let areas: [PlacementID]
    let slots: [String]

    static func make(
        _ kind: SpaceHistoryKind = .perScreen,
        mailFocus: Bool = false,
        third: Bool = false
    ) throws -> LineupDesk {
        let core = makeTestCore()
        let size = CGSize(width: 5120, height: 1440)
        let display = Display(
            id: DisplayID(7),
            name: "Wide",
            frame: CGRect(origin: .zero, size: size)
        )
        var split = try #require(
            ScreenSplit.whole(
                width: Int(size.width),
                height: Int(size.height)
            ).splitting(0, .sideBySide)
        )
        if third { split = try #require(split.splitting(1, .sideBySide)) }
        core.state.workspaces.setAreaSplits([display.fingerprint: split])
        core.state.workspaces.upsertDisplay(display)
        let areas = core.state.workspaces.placements(of: display.id)
            .map(\.id)
        try #require(areas.count == (third ? 3 : 2))
        var homes = [(1, 0), (2, 1), (3, 1), (4, 0), (5, 0), (6, 1)]
        if third { homes += [(7, 2), (8, 2)] }
        for (space, area) in homes {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        if third { core.state.workspaces.show(SpaceID(7), on: areas[2]) }
        core.spaceHistory.base = kind
        core.noteSpaceVisits()
        let slots = areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
        try #require(slots.count == areas.count)
        let desk = LineupDesk(core: core, areas: areas, slots: slots)
        desk.define("Project", ["1", "2"])
        desk.define("Mail", ["4", "3"], focusLeft: mailFocus)
        return desk
    }

    /// Defines a lineup by area, nil leaving one out.
    func define(
        _ name: String,
        _ spaces: [String?],
        focusLeft: Bool = false
    ) {
        var cells: [String: JSONValue] = [:]
        for (slot, space) in zip(slots, spaces) {
            cells[slot] = space.map(JSONValue.string)
        }
        var args: [JSONValue] = [.string(name), .object(cells)]
        if focusLeft {
            args.append(.object(["focus": .string(slots[0])]))
        }
        #expect(core.execute("define_lineup", args: args).isSuccess)
    }

    func go(_ space: String) {
        core.execute("focus_space", args: [.string(space)])
    }

    func show(_ lineup: String) {
        core.execute("focus_lineup", args: [.string(lineup)])
    }

    /// Presses the verb and reads what each area shows.
    func press() -> [String] {
        #expect(core.execute(Self.verb).isSuccess)
        return shown
    }

    var shown: [String] {
        areas.map { core.state.workspaces.activeSpace(on: $0)?.raw ?? "-" }
    }

    var focused: String? { core.state.workspaces.activeSpace?.raw }
    var lineup: String? { core.lineupHistory.current }
}
