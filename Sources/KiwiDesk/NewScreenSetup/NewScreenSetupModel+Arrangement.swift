import Foundation
import KiwiDeskCore

/// Moving the picked profile's Spaces between the connected screens
/// (#3644 ▸ previews item 1): a Space chip's "Screen N" pull-down,
/// the caption under a screen that shows another's Spaces, and
/// Restore Suggestion.
extension NewScreenSetupModel {
    /// Whether the chips move: a profile picked, the radio not on
    /// New, and a second screen to move to. Under New they show
    /// greyed (#171).
    var movesSpaces: Bool {
        picked != nil && choice != .new && screens.count > 1
    }

    /// Whether the picture greys: New with a profile picked, whose
    /// Spaces the other two choices would still place.
    var greysPicture: Bool { choice == .new && picked != nil }

    /// Whether an edit stands, which Restore Suggestion undoes.
    var isEdited: Bool { picked != nil && arrangement != suggestion }

    /// The number of the screen `space` shows on, nil off every
    /// connected screen.
    func screenNumber(of space: SpaceID) -> Int? {
        screens.first { $0.spaces.contains(space) }?.number
    }

    /// The captions under `screen`: one per screen number whose
    /// Spaces it also shows, in number order, each naming those
    /// Spaces in declared order.
    func moved(
        onto screen: NewScreenSetupScreen
    ) -> [(from: Int, spaces: [SpaceID])] {
        var groups: [Int: [SpaceID]] = [:]
        for space in screen.spaces where !followingMain.contains(space) {
            guard let home = homes[space], home != screen.number
            else { continue }
            groups[home, default: []].append(space)
        }
        return groups.keys.sorted().map { ($0, groups[$0] ?? []) }
    }
}
