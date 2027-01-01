import Foundation
import KiwiDeskCore

/// The words of a Jump to window row (#1875): Core hands over the
/// facts in a `JumpEntry` and the panel narrates them here (#96).
@MainActor
enum JumpRowText {
    /// One piece of the trailing column: a Space's glyph, when it
    /// has one, beside its words.
    struct Place: Equatable {
        let glyph: SpaceGlyph?
        let text: String
        /// `text` split around the screen's name, the one part a
        /// narrow row shortens (#2792); nil where none is named.
        var screen: ScreenRun? = nil
    }

    /// A Space's name: a numbered Space keeps the noun, a named one
    /// is its name.
    static func spaceName(_ id: SpaceID) -> String {
        guard Int(id.raw) != nil else { return id.raw }
        return L("jump.space.numbered", "Space %1$@", id.raw)
    }

    /// The trailing column at rest, nil where there is nothing to
    /// say. The Desktop shows only for a window on a Desktop its
    /// screen is not showing, and the screen only for one off the
    /// screen KiwiHub opened on (#2792). A hidden app and a
    /// minimized window sit under their section's header, which
    /// says so; a minimized window names the Space it belongs to.
    /// Under More windows no such header stands, so the row says it.
    static func place(of entry: JumpEntry, inMore: Bool = false) -> Place? {
        if inMore, let state = headedState(entry) {
            return Place(glyph: nil, text: state)
        }
        if entry.isHiddenApp { return nil }
        switch entry.status {
        case .minimized:
            return entry.space.map {
                Place(glyph: entry.spaceIcon, text: spaceName($0))
            }
        case .fullscreen:
            return Place(
                glyph: nil,
                text: L("jump.status.fullscreen", "Full Screen")
            )
        case .away(let desktop):
            return awayPlace(entry, desktop: desktop)
        case .shown:
            return entry.space.map { space in
                guard let screen = entry.screen else {
                    return Place(
                        glyph: entry.spaceIcon,
                        text: spaceName(space)
                    )
                }
                return shownPlace(entry, space: space, screen: screen)
            }
        // Its header says where it is.
        case .pocketed:
            return nil
        }
    }

    /// The current Space, as ⇧ names it beside the source.
    static func here(of snapshot: JumpSnapshot) -> Place? {
        snapshot.here.map {
            Place(glyph: snapshot.hereIcon, text: spaceName($0))
        }
    }

    /// The frame ⇧ draws on the selected row: where it is, then
    /// where Move here takes it.
    static var wayHereFrame: String {
        L("jump.place.way_here", "%1$@ → %2$@")
    }

    /// The frame ⌥ draws on that row: the two Spaces Swap here
    /// trades between (#2885).
    static var waySwapFrame: String {
        L("jump.place.way_swap", "%1$@ ⇄ %2$@")
    }

    /// The Hidden section's header — a key apart from a hidden
    /// app's spoken status, whose word agrees with one app, not
    /// many.
    static var hidden: String {
        L("jump.section.hidden", "Hidden")
    }

    /// The Minimized section's header, apart from a window's
    /// spoken status for the same reason.
    static var minimized: String {
        L("jump.section.minimized", "Minimized")
    }

    /// The header above the rows of apps the lens on does not hold
    /// (#2103 ruling 36).
    static var otherApps: String {
        L("jump.section.other_apps", "Other apps")
    }

    /// The Pocket section's header (#2446): "Pocket" stays English
    /// in every catalog, as Sticky does.
    static var pocket: String {
        L("jump.section.pocket", "Pocket")
    }

    static func header(_ section: JumpList.Section) -> String {
        switch section {
        case .minimized: return minimized
        case .hidden: return hidden
        case .pocket: return pocket
        case .otherApps: return otherApps
        case .applications: return JumpAppText.header
        }
    }

    /// What the row shows as its title: the window's title after
    /// its app, or the app alone where the window has none.
    static var titleFrame: String {
        L("jump.row.title", "%1$@ · %2$@")
    }

    /// The row as VoiceOver reads it: app, title, Space, Desktop.
    static func spoken(_ entry: JumpEntry) -> String {
        let place = spokenPlace(entry)
        switch (entry.title.isEmpty, place) {
        case (false, let place?):
            return L(
                "jump.row.ax.full",
                "%1$@, %2$@, %3$@",
                entry.app,
                entry.title,
                place
            )
        case (false, nil):
            return L(
                "jump.row.ax.titled",
                "%1$@, %2$@",
                entry.app,
                entry.title
            )
        case (true, let place?):
            return L(
                "jump.row.ax.placed",
                "%1$@, %2$@",
                entry.app,
                place
            )
        case (true, nil):
            return entry.app
        }
    }

    private static func awayPlace(
        _ entry: JumpEntry,
        desktop: Int?
    ) -> Place? {
        let name = entry.space.map(spaceName)
        if let screen = entry.screen {
            return awayScreenPlace(
                entry,
                name: name,
                desktop: desktop,
                screen: screen
            )
        }
        switch (name, desktop) {
        case (let name?, let desktop?):
            return Place(
                glyph: entry.spaceIcon,
                text: L(
                    "jump.place.away",
                    "%1$@ · Desktop %2$d",
                    name,
                    desktop
                )
            )
        case (nil, let desktop?):
            return Place(glyph: nil, text: desktopName(desktop))
        case (let name?, nil):
            return Place(glyph: entry.spaceIcon, text: name)
        case (nil, nil):
            return nil
        }
    }

    static func desktopName(_ number: Int) -> String {
        L("jump.place.desktop", "Desktop %1$d", number)
    }

    /// The place, led by a floating or sticky state (#3769).
    private static func spokenPlace(_ entry: JumpEntry) -> String? {
        guard let state = JumpRowMark.of(entry)?.word else {
            return basePlace(entry)
        }
        guard let place = basePlace(entry) else { return state }
        return L("jump.row.ax.state_place", "%1$@, %2$@", state, place)
    }

    /// The state a section's header names, in one row's words.
    private static func headedState(_ entry: JumpEntry) -> String? {
        if entry.isHiddenApp {
            return L("jump.status.hidden", "Hidden")
        }
        if entry.status == .minimized {
            return L("jump.status.minimized", "Minimized")
        }
        if entry.isPocketed {
            return L("jump.status.pocketed", "In your pocket")
        }
        return nil
    }

    private static func basePlace(_ entry: JumpEntry) -> String? {
        if let state = headedState(entry) { return state }
        if let spoken = spokenScreenPlace(entry) { return spoken }
        guard case .away(let desktop?) = entry.status,
            !entry.isHiddenApp
        else { return place(of: entry)?.text }
        guard let space = entry.space else {
            return desktopName(desktop)
        }
        return L(
            "jump.row.ax.away",
            "%1$@, Desktop %2$d",
            spaceName(space),
            desktop
        )
    }
}
