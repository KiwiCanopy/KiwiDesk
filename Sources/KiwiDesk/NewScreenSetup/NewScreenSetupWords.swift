import Foundation
import KiwiDeskCore

/// The New Screen Setup window's words (#3648 ▸ Sitting A copy,
/// revision 2). Core names the ask; these narrate it.
@MainActor
enum NewScreenSetupWords {
    static var title: String {
        L("new_screen_setup.title", "New Screen Setup")
    }

    static func headline(_ count: Int) -> String {
        count == 1
            ? L(
                "new_screen_setup.headline.one",
                "Choose the profile for this screen"
            )
            : L(
                "new_screen_setup.headline.arrange",
                "Choose the profile and where its Spaces go"
            )
    }

    static var subline: String {
        L(
            "new_screen_setup.subline",
            "Each screen\u{2019}s number decides which Spaces it shows."
        )
    }

    /// What runs now, which Later keeps; `change` names what its
    /// suggestion did (#3644 ▸ previews copy deck).
    static func status(
        _ ask: NewScreenSetup,
        change: ScreenOrder.Change?
    ) -> String {
        let one = ask.screenCount == 1
        if let desktop = ask.boundDesktop, let name = ask.suggested {
            return L(
                "new_screen_setup.status.bound",
                "Desktop %1$d loaded %2$@ on these screens. That "
                    + "profile hasn\u{2019}t been used with them before. "
                    + "Use it here to keep these screen numbers.",
                desktop,
                name
            )
        }
        guard let name = ask.suggested else {
            return one
                ? L(
                    "new_screen_setup.status.standard.one",
                    "KiwiDesk hasn\u{2019}t used this screen on its own "
                        + "before. For now, it uses the Standard Spaces."
                )
                : L(
                    "new_screen_setup.status.standard.many",
                    "KiwiDesk hasn\u{2019}t used these screens together "
                        + "before. For now, they use the Standard Spaces."
                )
        }
        if let change {
            return changeStatus(name, change: change, one: one)
        }
        return one
            ? L(
                "new_screen_setup.status.one",
                "KiwiDesk hasn\u{2019}t used this screen on its own "
                    + "before. For now, it uses %1$@.",
                name
            )
            : L(
                "new_screen_setup.status.many",
                "KiwiDesk hasn\u{2019}t used these screens together "
                    + "before. For now, they use %1$@.",
                name
            )
    }

    static var profileLabel: String {
        L("new_screen_setup.profile", "Profile")
    }

    /// The Profile row's name for the Standard.
    static var standard: String {
        L("new_screen_setup.standard", "Standard Spaces")
    }

    /// A screen's number pop-up, named for its screen.
    static func numberLabel(_ screen: String) -> String {
        L("new_screen_setup.number.ax", "Number of %1$@", screen)
    }

    static func keepsTag(_ number: Int, profile: String) -> String {
        L(
            "new_screen_setup.tag.keeps",
            "keeps %1$d, as in %2$@",
            number,
            profile
        )
    }

    static func newTag(_ number: Int) -> String {
        L("new_screen_setup.tag.new", "new · takes %1$d", number)
    }

    static var standardCaption: String {
        L(
            "new_screen_setup.caption.standard",
            "The Standard Spaces number new screens left to right."
        )
    }

    static var pictureCaption: String {
        L(
            "new_screen_setup.caption.picture",
            "Each screen gets its number\u{2019}s Spaces. To swap two "
                + "screens, choose another number on a screen\u{2019}s "
                + "badge."
        )
    }

    static func useOption(_ name: String) -> String {
        L("new_screen_setup.use", "Use %1$@", name)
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

    static func copyOption(_ name: String) -> String {
        L("new_screen_setup.copy", "Copy %1$@…", name)
    }

    static func copyCaption(_ name: String) -> String {
        L(
            "new_screen_setup.copy.caption",
            "A new profile that starts as %1$@. Changes to one leave "
                + "the other alone.",
            name
        )
    }

    static var newOption: String {
        L("new_screen_setup.new", "New profile from Standard…")
    }

    static func newCaption(_ count: Int) -> String {
        count == 1
            ? L(
                "new_screen_setup.new.caption.one",
                "A new profile with the Standard Spaces, laid out for "
                    + "this screen."
            )
            : L(
                "new_screen_setup.new.caption.many",
                "A new profile with the Standard Spaces, laid out for "
                    + "these screens."
            )
    }

    /// The checkbox; nil `name` is a profile Copy… or New makes.
    static func alwaysUse(_ name: String?, count: Int) -> String {
        switch (name, count == 1) {
        case (let name?, true):
            L(
                "new_screen_setup.always.one",
                "Always use %1$@ for 1 screen",
                name
            )
        case (let name?, false):
            L(
                "new_screen_setup.always.many",
                "Always use %1$@ for %2$d screens",
                name,
                count
            )
        case (nil, true):
            L(
                "new_screen_setup.always_new.one",
                "Always use the new profile for 1 screen"
            )
        case (nil, false):
            L(
                "new_screen_setup.always_new.many",
                "Always use the new profile for %1$d screens",
                count
            )
        }
    }

    static var later: String { L("new_screen_setup.later", "Later") }

    static func laterHelp(_ name: String?) -> String {
        guard let name else {
            return L(
                "new_screen_setup.later.help.standard",
                "Keeps the Standard Spaces for now and asks again the next "
                    + "time you connect these screens."
            )
        }
        return L(
            "new_screen_setup.later.help",
            "Keeps %1$@ for now and asks again the next time you "
                + "connect these screens.",
            name
        )
    }

    static var useButton: String { L("new_screen_setup.button.use", "Use") }
    static var copyButton: String {
        L("new_screen_setup.button.copy", "Copy…")
    }
    static var newButton: String {
        L("new_screen_setup.button.new", "New Profile…")
    }

    /// The `?`; the controls it names are interpolated (#818).
    static var help: String {
        L(
            "new_screen_setup.help.first_time",
            "A profile is a set of Spaces with their layouts and "
                + "shortcuts. It places its Spaces by screen number, so "
                + "the screen numbered 2 gets Screen 2\u{2019}s Spaces on "
                + "every setup the profile is used on. A screen the "
                + "profile already knows keeps its number; a new one "
                + "takes a free number.\n\n%1$@: these screens join the "
                + "profile. The first time it\u{2019}s used on this many "
                + "screens, you place its Spaces here; after that, only "
                + "the numbers change here.\nCopy: a new profile "
                + "starts as that one; after that, the two change "
                + "apart.\nNew profile "
                + "from Standard: a new profile starts from KiwiDesk\u{2019}s "
                + "Standard Spaces.\n\n%2$@ keeps what\u{2019}s on the "
                + "screens now and asks again next time. Always use makes "
                + "the profile the default for that many screens; change "
                + "it, or a screen\u{2019}s number, in %3$@ ▸ %4$@.",
            useButton,
            later,
            L("home.title", "Settings"),
            L("destination.monitors", "Screens")
        )
    }

    static func failed(_ error: Error) -> String {
        if case NewScreenSetupRefusal.arrangementStored = error {
            return L(
                "new_screen_setup.failed.arrangement_stored",
                "This profile already places its Spaces on this many "
                    + "screens, so only the screen numbers can change "
                    + "here."
            )
        }
        if case NewScreenSetupRefusal.noStandard = error {
            return L(
                "new_screen_setup.failed.no_standard",
                "KiwiDesk has no Standard Spaces for this many screens."
            )
        }
        return L(
            "new_screen_setup.failed",
            "The screens couldn\u{2019}t be set up: %1$@",
            NewerFormatText.detail(error)
        )
    }
}
