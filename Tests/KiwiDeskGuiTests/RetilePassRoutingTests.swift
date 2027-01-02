import Foundation
import Testing

/// `RetilePass` (#1488) is a choice every non-event retile
/// spells at its call site: `.apply` re-issues every frame AND
/// probes past corroborated bounds (#1055), `.reissue` re-issues
/// alone, `.spaceSwitch` for the Spaces that came into view. The
/// probe used to ride the re-issue flag, and a Space
/// switch that needed only the re-issue probed too — under which
/// the automatic track count and every heal stand down, so each
/// return redrew the overlap the heal had removed. Nothing about
/// the wrong case LOOKS wrong: it compiles, the frames go out,
/// and the damage is a count one track too wide on a real
/// screen. So the map below is the control: a file that spells
/// either case fails here until its author says which it is and
/// why — per file, per case, with today's exact counts, so an
/// unlisted site fails on arrival and a listed one that lost
/// its spelling (a switch quietly back on a bare `retile()`, or
/// on `.apply`) fails too.
///
/// The `BatchSizingRoutingTests` shape; `RetilePass`'s doc
/// comment and state-and-layout.md point here rather than
/// keeping a second copy of the list.
@Suite("Retile pass routing (#1488)", .tags(.census))
struct RetilePassRoutingTests {
    private struct Site: Equatable {
        let applies: Int
        let reissues: Int
        var switches = 0
    }

    private var sourcesRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
    }

    /// Every file that may spell a pass, by path under `Sources`,
    /// with today's exact counts and its reason. Anything absent
    /// must spell neither.
    private let allowed: [String: Site] = [
        // `.apply` — an explicit apply (§5): a `set_*` verb, a
        // profile or config apply, a restore, a reset.
        "KiwiDeskCore/App/KiwiCore+BackupRestore.swift":
            Site(applies: 1, reissues: 0),
        "KiwiDeskCore/App/KiwiCore+GuiConfig.swift":
            Site(applies: 1, reissues: 0),
        "KiwiDeskCore/App/KiwiCore+Reset.swift":
            Site(applies: 1, reissues: 0),
        // New Space from the bar's menu and the Space overview, as
        // `create_space` applies (#4530, #4528).
        "KiwiDeskCore/App/KiwiCore+SpaceChipLifecycle.swift":
            Site(applies: 1, reissues: 0),
        // The tour's live look (#1720): a paint of the shelf.
        "KiwiDeskCore/App/KiwiCore+ShelfPaint.swift":
            Site(applies: 1, reissues: 0),
        // An undo or redo of the layout (#3515): a stored
        // arrangement put back, an explicit apply.
        "KiwiDeskCore/Commands/KiwiCore+LayoutUndo.swift":
            Site(applies: 1, reissues: 0),
        // `look.apply` (#1685): a look worn live, an explicit apply.
        "KiwiDeskCore/Commands/KiwiCore+LookCommands.swift":
            Site(applies: 1, reissues: 0),
        // A shared look that changed repaints the live screen
        // wearing it (#1752): an explicit look write, re-issued.
        "KiwiDeskCore/App/KiwiCore+SharedLookWrite.swift":
            Site(applies: 1, reissues: 0),
        "KiwiDeskCore/Commands/KiwiCore+SetMode.swift":
            Site(applies: 1, reissues: 0),
        // A tiling resume (#3008) and the app-wide start value it
        // follows: an explicit apply laying the Space out again.
        "KiwiDeskCore/App/KiwiCore+TilingToggle.swift":
            Site(applies: 2, reissues: 0),
        // A Settings Save of the start value (#3089): the same
        // explicit apply, through the Save's one door.
        "KiwiDeskCore/Profiles/KiwiCore+TilingToggleReach.swift":
            Site(applies: 1, reissues: 0),
        // Save as new's own tiling start value (#4513), applied as a
        // Settings Save of it is.
        "KiwiDeskCore/Profiles/KiwiCore+SaveAsNewValues.swift":
            Site(applies: 1, reissues: 0),
        // `revert_settings` (#2411): stored values applied live,
        // an explicit apply like the setters it undoes.
        "KiwiDeskCore/Commands/KiwiCore+RevertSettings.swift":
            Site(applies: 1, reissues: 0),
        // `set_display_areas` (#4322): a divider moved by a point
        // still moves the windows beside it.
        "KiwiDeskCore/Commands/KiwiCore+DisplayAreaCommands.swift":
            Site(applies: 1, reissues: 0),
        // A Space's rename, as the Save of one applies, and
        // `reset_space_overrides`, a setter's opposite (#4362).
        "KiwiDeskCore/Commands/KiwiCore+ArrangementCommands.swift":
            Site(applies: 2, reissues: 0),
        // `unpin_space` and `renumber_screen` (#4360), as the pin.
        "KiwiDeskCore/Commands/KiwiCore+ScreenPinCommands.swift":
            Site(applies: 2, reissues: 0),
        "KiwiDeskCore/Commands/KiwiCore+GapCommands.swift":
            Site(applies: 3, reissues: 0),
        "KiwiDeskCore/Commands/KiwiCore+LayoutCommands.swift":
            Site(applies: 1, reissues: 0),
        "KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift":
            Site(applies: 1, reissues: 0),
        "KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift":
            Site(applies: 2, reissues: 0),
        // Profile applies classify themselves through
        // `forceRetile` (profiles.md); both spellings are the
        // one ternary each.
        "KiwiDeskCore/Profiles/KiwiCore+ProfileResolution.swift":
            Site(applies: 2, reissues: 0),

        // `.reissue` — a Space or Desktop activation, whose
        // lagging echoes would strand windows behind the
        // "already there" check, and which asks for no probe.
        // A switch the user made is `.spaceSwitch`; boot, a wake and a
        // restore re-issue everything.
        "KiwiDeskCore/Commands/KiwiCore+SpaceTransition.swift":
            Site(applies: 0, reissues: 1, switches: 1),
        // The switch's 300 ms settle re-issue (#207), as its door and
        // its scheduler default to.
        "KiwiDeskCore/Commands/KiwiCore+SpaceFocusHandoff.swift":
            Site(applies: 0, reissues: 0, switches: 2),
        // A follow is a switch, save after a screen change or a
        // restore, which may have moved windows on a Space that stays.
        "KiwiDeskCore/Commands/KiwiCore+DisplayFocus.swift":
            Site(applies: 0, reissues: 0, switches: 1),
        "KiwiDeskCore/Profiles/KiwiCore+UnplugFocus.swift":
            Site(applies: 0, reissues: 1),
        "KiwiDeskCore/Profiles/KiwiCore+RestoreFollow.swift":
            Site(applies: 0, reissues: 1),
        // The native Desktop switch, the secondary-display switch
        // it drives (#888), and that one beside a main screen in
        // full screen (#4348).
        "KiwiDeskCore/Profiles/KiwiCore+Desktops.swift":
            Site(applies: 0, reissues: 3),
        // The Desktop switch's settle.
        "KiwiDeskCore/Profiles/KiwiCore+DesktopSettle.swift":
            Site(applies: 0, reissues: 1),
        // A drag across displays activates the destination Space
        // (and its revert the origin's); a membership move must
        // apply exactly, and neither is an apply.
        "KiwiDeskCore/Tiling/KiwiCore+DragCrossing.swift":
            Site(applies: 0, reissues: 2),
        // The Space Bar drop activates the target.
        "KiwiDeskCore/Bar/KiwiCore+SpaceBarDrop.swift":
            Site(applies: 0, reissues: 1),
    ]

    private static let applyPattern = "pass: \\.apply\\b|\\? \\.apply\\b"
    private static let reissuePattern =
        "pass: \\.reissue\\b|: \\.reissue[,)]"
    private static let switchPattern =
        "(pass:|\\?|RetilePass =) \\.spaceSwitch\\b"
    /// The retired spelling: a `retile(force:` would not compile
    /// today, but a re-added `force` parameter would.
    private static let retiredPattern = "retile\\([^)]*force:"

    @Test("Every spelled pass is a listed one, and the list is exact")
    func passesStayInsideTheAllowlist() throws {
        var found: [String: Site] = [:]
        let root = sourcesRoot
        let prefix = root.path + "/"
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let site = Site(
                applies: Self.matches(Self.applyPattern, in: source),
                reissues: Self.matches(
                    Self.reissuePattern,
                    in: source
                ),
                switches: Self.matches(Self.switchPattern, in: source)
            )
            let retired =
                "\(file.lastPathComponent) spells retile(force:)"
            #expect(
                Self.matches(Self.retiredPattern, in: source) == 0,
                Comment(rawValue: retired)
            )
            guard site != Site(applies: 0, reissues: 0)
            else { continue }
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            found[key] = site
        }
        #expect(!found.isEmpty, "the scan reached no site at all")
        for (file, site) in found.sorted(by: { $0.key < $1.key }) {
            let unlisted =
                "\(file) spells .apply \(site.applies) time(s) and "
                + ".reissue \(site.reissues), .spaceSwitch "
                + "\(site.switches) — classify it (#1488) "
                + "and re-pin the counts here"
            #expect(
                allowed[file] == site,
                Comment(rawValue: unlisted)
            )
        }
        for (file, expected) in allowed {
            let vanished =
                "\(file) no longer matches its entry "
                + "(\(expected.applies) applies, "
                + "\(expected.reissues) reissues, "
                + "\(expected.switches) switches) — drop or re-pin it"
            #expect(
                found[file] == expected,
                Comment(rawValue: vanished)
            )
        }
    }

    private static func matches(
        _ pattern: String,
        in source: String
    ) -> Int {
        SourceScan.allMatchGroups(in: source, pattern: pattern, groups: [0])
            .count
    }
}
