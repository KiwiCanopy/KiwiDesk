import Foundation
import KiwiDeskCore

/// The New Screen Setup window's words for moving Spaces between
/// screens and for the Standard pick (#3644 ▸ previews items 1 and
/// 8, copy approved 2026-11-30).
extension NewScreenSetupWords {
    /// Under the Profile menu while the Standard is picked
    /// (#3644 ▸ previews ruling 7).
    static func standardLine(_ count: Int) -> String {
        count == 1
            ? L(
                "new_screen_setup.standard_line.one",
                "The Standard setup lays out its Spaces automatically "
                    + "for this screen."
            )
            : L(
                "new_screen_setup.standard_line.many",
                "The Standard setup lays out its Spaces automatically "
                    + "for these screens."
            )
    }

    /// Under the picture where the chips move (#3644 ▸ previews
    /// item 1).
    static var movesCaption: String {
        L(
            "new_screen_setup.caption.picture.moves",
            "Each screen gets its number\u{2019}s Spaces. Click a Space "
                + "to move it to another screen. To swap two screens, "
                + "choose another number on a screen\u{2019}s badge."
        )
    }

    /// Under the one screen's picture, whose chips have nowhere to
    /// go.
    static func oneScreenCaption(_ profile: String) -> String {
        L(
            "new_screen_setup.caption.one_screen",
            "All of %1$@\u{2019}s Spaces show on this screen.",
            profile
        )
    }

    /// Under a screen showing Spaces of another number; `spaces` is
    /// already a list.
    static func movedCaption(
        _ screen: String,
        from number: Int,
        spaces: String
    ) -> String {
        L(
            "new_screen_setup.caption.moved",
            "%1$@ also shows Screen %2$d\u{2019}s Spaces: %3$@.",
            screen,
            number,
            spaces
        )
    }

    static var restore: String {
        L("new_screen_setup.restore", "Restore Suggestion")
    }

    /// The one greyed item of a Space that follows the main screen.
    static var followsMain: String {
        L("new_screen_setup.follows_main", "Follows the main screen")
    }

    /// A Space chip's pull-down, named for its Space.
    static func spaceLabel(_ space: String) -> String {
        L("new_screen_setup.space.ax", "Screen for Space %1$@", space)
    }
}
