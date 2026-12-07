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
                "The Standard Spaces lay out automatically for this screen."
            )
            : L(
                "new_screen_setup.standard_line.many",
                "The Standard Spaces lay out automatically for these screens."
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

    /// Under the picture where Use only renumbers (#3644 ▸ ruling
    /// 2026-12-03): where the Spaces move instead.
    static func knownCaption(_ profile: String) -> String {
        L(
            "new_screen_setup.caption.known",
            "Once %1$@ is in use, you can move its Spaces in %2$@ ▸ %3$@.",
            profile,
            L("home.title", "Settings"),
            L("destination.monitors", "Screens")
        )
    }

    /// Use's caption: on a count `name` stores, its Spaces stay
    /// put; the first time, where they go here is stored (#3644 ▸
    /// ruling 2026-12-03).
    static func useCaption(_ name: String, stored: Bool) -> String {
        stored
            ? L(
                "new_screen_setup.use.caption.known",
                "Its Spaces go where %1$@ already puts them on this many "
                    + "screens.",
                name
            )
            : L(
                "new_screen_setup.use.caption.first",
                "Where you put its Spaces here is where %1$@ puts them "
                    + "whenever you connect this many screens.",
                name
            )
    }

    /// Core's refusal of a moved Space on a count the pick stores;
    /// the window sends none, so a caller that does reads this.
    static var arrangementStored: String {
        L(
            "new_screen_setup.failed.arrangement_stored",
            "This profile already places its Spaces on this many "
                + "screens, so only the screen numbers can change "
                + "here."
        )
    }

    static var restore: String {
        L("new_screen_setup.restore", "Restore Suggestion")
    }

    /// The one greyed item of a Space that follows the main screen.
    static var followsMain: String {
        L("monitor_card.follows_main", "Follows main screen")
    }

    /// A Space chip's pull-down, named for its Space.
    static func spaceLabel(_ space: String) -> String {
        L("new_screen_setup.space.ax", "Screen for Space %1$@", space)
    }

    /// The status line where `name` runs a suggestion: the Spaces
    /// of gone screens that land on Screen 1, else the screens that
    /// take a new number. A gone screen outranks a new one, since
    /// its Spaces moved; a new screen beside it goes unnamed.
    static func changeStatus(
        _ name: String,
        change: ScreenOrder.Change,
        one: Bool
    ) -> String {
        if !change.gone.isEmpty {
            return fewer(name, gone: change.gone, one: one)
        }
        let added = change.added
        guard added.count == 1, let number = added.first else {
            return L(
                "new_screen_setup.status.more.several",
                "%1$@ hasn\u{2019}t been used with these screens "
                    + "before. For now, the new screens take Screens "
                    + "%2$@, with one temporary Space each.",
                name,
                numbers(added)
            )
        }
        return L(
            "new_screen_setup.status.more",
            "%1$@ hasn\u{2019}t been used with these screens "
                + "before. For now, the new screen takes Screen %2$d "
                + "with one temporary Space.",
            name,
            number
        )
    }

    private static func fewer(
        _ name: String,
        gone: [Int],
        one: Bool
    ) -> String {
        switch (gone.count == 1 ? gone.first : nil, one) {
        case (let number?, true):
            L(
                "new_screen_setup.status.fewer.one",
                "%1$@ hasn\u{2019}t been used on this screen on its own "
                    + "before. For now, Screen %2$d\u{2019}s Spaces show "
                    + "here too.",
                name,
                number
            )
        case (let number?, false):
            L(
                "new_screen_setup.status.fewer.many",
                "%1$@ hasn\u{2019}t been used with these screens "
                    + "before. For now, Screen %2$d\u{2019}s Spaces show "
                    + "on Screen 1.",
                name,
                number
            )
        case (nil, true):
            L(
                "new_screen_setup.status.fewer.one.several",
                "%1$@ hasn\u{2019}t been used on this screen on its own "
                    + "before. For now, the Spaces of Screens %2$@ show "
                    + "here too.",
                name,
                numbers(gone)
            )
        case (nil, false):
            L(
                "new_screen_setup.status.fewer.many.several",
                "%1$@ hasn\u{2019}t been used with these screens "
                    + "before. For now, the Spaces of Screens %2$@ show "
                    + "on Screen 1.",
                name,
                numbers(gone)
            )
        }
    }

    /// A seed chip's help (#3802): what a temporary Space is and
    /// which buttons keep it; where the chips move, how to show a
    /// profile Space there instead.
    static func seedHelp(moves: Bool) -> String {
        moves
            ? L(
                "new_screen_setup.seed.help.moves",
                "A temporary Space for this screen. It goes away once "
                    + "its last window leaves, unless you add it to a "
                    + "profile with %1$@, %2$@ or %3$@. To show one of "
                    + "the profile\u{2019}s own Spaces here instead, "
                    + "move that Space to this screen.",
                useButton,
                copyButton,
                newButton
            )
            : L(
                "new_screen_setup.seed.help",
                "A temporary Space for this screen. It goes away once "
                    + "its last window leaves, unless you add it to a "
                    + "profile with %1$@, %2$@ or %3$@.",
                useButton,
                copyButton,
                newButton
            )
    }

    /// What VoiceOver hears for a seed chip.
    static func seedLabel(_ space: String) -> String {
        L("new_screen_setup.seed.ax", "Space %1$@, temporary", space)
    }

    /// Under the picture where the chips move and a screen shows a
    /// seed (#3802).
    static func temporaryCaption(_ profile: String) -> String {
        L(
            "new_screen_setup.caption.temporary",
            "An hourglass marks a temporary Space, made for a screen "
                + "with none of %1$@\u{2019}s Spaces. To use one of its "
                + "Spaces there instead, move it to that screen.",
            profile
        )
    }

    /// Screen numbers as a list ("2 and 3"): bare numbers, so no
    /// word in the frame has to agree with them.
    private static func numbers(_ numbers: [Int]) -> String {
        LocalizedList.join(numbers.map(String.init))
    }

    /// New Profile… as the only choice: what the button makes, the
    /// button named by its own label (#818).
    static func newOnly(_ count: Int) -> String {
        count == 1
            ? L(
                "new_screen_setup.new.only.one",
                "%1$@ creates a new profile with the Standard Spaces, "
                    + "laid out for this screen.",
                newButton
            )
            : L(
                "new_screen_setup.new.only.many",
                "%1$@ creates a new profile with the Standard Spaces, "
                    + "laid out for these screens.",
                newButton
            )
    }
}
