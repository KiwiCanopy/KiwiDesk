import Foundation
import KiwiDeskCore

/// Moving the picked profile's Spaces between the connected screens
/// (#3644 ▸ previews item 1): a Space chip's "Screen N" pull-down,
/// the caption under a screen that shows another's Spaces, and
/// Restore Suggestion.
extension NewScreenSetupModel {
    /// Whether the chips move: a profile picked, a second screen to
    /// move to, and Copy…, or Use on a count the profile does not
    /// know yet (#3644 ▸ ruling 2026-12-03). Under New they show
    /// greyed (#171); under Use on a known count, plain.
    var movesSpaces: Bool {
        picked != nil && screens.count > 1 && !fixesArrangement
            && choice != .new
    }

    /// Use on a count the pick stores: its Spaces stay where it puts
    /// them, and only the numbers move.
    var fixesArrangement: Bool { choice == .use && storesArrangement }

    /// The arrangement the picture shows: the suggestion where Use
    /// fixes it, else the edits, which a choice that moves keeps.
    var shownArrangement: [SpaceID: ScreenSlotKey] {
        fixesArrangement ? suggestion : arrangement
    }

    /// Whether edits are held, shown or not.
    var holdsEdits: Bool { picked != nil && arrangement != suggestion }

    /// Whether the picture greys: New with a profile picked, whose
    /// Spaces the other two choices would still place.
    var greysPicture: Bool { choice == .new && picked != nil }

    /// Whether a shown edit stands, which Restore Suggestion undoes.
    var isEdited: Bool { !fixesArrangement && holdsEdits }

    /// The number of the screen `space` shows on, nil off every
    /// connected screen.
    func screenNumber(of space: SpaceID) -> Int? {
        screens.first { $0.spaces.contains(space) }?.number
    }

    /// The captions under `screen`: one per home whose Spaces it
    /// also shows — another connected screen's number, or a gone
    /// screen's, which may equal this one's — each naming those
    /// Spaces in declared order.
    func moved(
        onto screen: NewScreenSetupScreen
    ) -> [(from: Int, spaces: [SpaceID])] {
        var groups: [ScreenOrder.Home: [SpaceID]] = [:]
        var homesInOrder: [ScreenOrder.Home] = []
        for space in screen.spaces where !followingMain.contains(space) {
            guard let home = homes[space], home != .screen(screen.number)
            else { continue }
            if groups[home] == nil { homesInOrder.append(home) }
            groups[home, default: []].append(space)
        }
        return homesInOrder.sorted { Self.rank($0) < Self.rank($1) }
            .map { (Self.number($0), groups[$0] ?? []) }
    }

    private static func number(_ home: ScreenOrder.Home) -> Int {
        switch home {
        case .screen(let number), .gone(let number): number
        }
    }

    /// Connected screens first, each kind by number.
    private static func rank(_ home: ScreenOrder.Home) -> (Int, Int) {
        switch home {
        case .screen(let number): (0, number)
        case .gone(let number): (1, number)
        }
    }
}
