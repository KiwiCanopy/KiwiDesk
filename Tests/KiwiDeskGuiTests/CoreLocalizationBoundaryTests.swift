import Foundation
import Testing

/// `KiwiDeskCore` must not render a user-facing sentence and hand
/// it to the GUI (#96): it reports **structure** — a case, an
/// enum, a value type — and the GUI says it in the user's
/// language (`Conflict` → `ConflictText`, `ConfigIssue.Kind` →
/// `ConfigIssueText`).
///
/// `core-boundaries.md` asserted this as "Core holds no `L()`
/// call site outside `Localization/`" with nothing enforcing it,
/// and by #601 five files falsified it — a rule that loads on
/// every Core edit, teaching a guarantee the tree did not keep.
/// This is that guard.
///
/// **It pins the file list, not the phrasing**, because the
/// literal ban was the wrong rule: Core draws some of its own UI,
/// and that copy crosses no seam. The `allowed` map says which
/// and why.
///
/// **Know what this does NOT cover.** The invariant forbids a
/// finished sentence crossing Core → GUI, and the worst form of
/// that never used `L()` at all: four `ConfigIssue` messages —
/// and, found by the review of the very commit that added this
/// guard, three `StandardLayout` preset summaries — were
/// hardcoded English, invisible to `scripts/extract-keys`, so no
/// locale could translate them however complete it was. A `L()`
/// scan cannot see that class by construction.
///
/// What covers it is per family, not global: Core carries
/// structure instead of copy, and a renderer test proves the
/// family still resolves through a catalog
/// (`ConfigIssueTextTests`). So a
/// NEW family of Core-authored user-facing text needs its own
/// renderer test — this suite will not notice it.
///
/// Limits, all failing **OPEN**: a sentence built in Core
/// without `L()` is invisible here (see above — structure is the
/// defence); `SourceScan.stripComments` cuts each line at its
/// first `//`, so a `//` inside a string literal preceding a
/// call on the same line would erase it (`ServiceManager.swift`
/// carries two, in a file with no `L(`); and
/// `LocalizationManager.shared.string(_:_:)` is public, so a
/// Core file calling it directly scores zero here AND is missed
/// by `scripts/extract-keys`, whose regex keys on the same `L(`
/// shape — a call that looks localized, never enters a catalog,
/// and never translates. Nothing does that today.
///
/// Lives in the GUI test target only because `SourceScan` does;
/// it scans `Sources/KiwiDeskCore`.
@Suite("Core localization boundary", .tags(.census))
struct CoreLocalizationBoundaryTests {
    private var coreRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    /// Every file in Core allowed to call `L()`, by path, with
    /// today's exact count and why it is not a seam crossing.
    /// Anything absent must be at zero.
    ///
    /// **This map is the exemption list** — `core-boundaries.md`
    /// carries the principle and points here for the files,
    /// rather than restating them.
    private let allowed: [String: Int] = [
        // `L` itself: the plain declaration and the
        // interpolating overload. Both public.
        "Localization/LocalizationManager.swift": 2,
        // Copy for UI that Core itself draws. It reaches a
        // Core-side overlay and never a `Sources/KiwiDesk`
        // consumer, so there is no Core → GUI seam to cross.
        //
        // The sticky mark: `+StickyMarks` is NOT a view — it is
        // a `KiwiCore` extension authoring pill sentences that
        // it hands to `StickyMarkManager.flash`. It is exempt
        // because the renderer is also in Core, so if the
        // overlays ever move to `Sources/KiwiDesk` these three
        // become real violations, with no compiler event to say
        // so. Re-check this entry if that move happens.
        "App/KiwiCore+StickyMarks.swift": 3,
        // The refusal pills (#933, #1055, #1091, widened #1255,
        // #1258) are the same shape as `+StickyMarks`: sentences
        // authored in Core for the Core-drawn `SizeLimitOverlay`,
        // never handed across the #96 seam. Since #1258 they are
        // authored in ONE renderer keyed by the refusal's own
        // case rather than in whichever `refuse*` function a call
        // site picked — which is why the count sits on the type's
        // file and the funnel's file holds none: the two
        // own-minimum and two neighbor-minimum readings (the
        // configured floor and the app's, #1261), the two
        // own-maximum readings (learned bound and screen edge),
        // the two no-axis-here readings, the two
        // nothing-to-divide readings, layout-has-no-resizing,
        // window-is-fullscreen (#1298) and Grid's two no-other-
        // track readings (#2707), the float-move verbs' three
        // refusals (#3007, #2972), the two ratio-limit readings
        // (#3643), and a Scrolling row that fills its screen
        // (#4619). Same caveat as `+StickyMarks` if
        // the overlays ever move out of Core.
        "Commands/ResizeRefusal+Rendering.swift": 22,
        // The Tile refusal's reasons (#1810), the pocket's among
        // them (#2446), drawn on the same pill and on the bar
        // menu's greyed row, both Core's.
        "Commands/AutoFloatReason+Rendering.swift": 7,
        // The pocket's sticky refusal (#2446), its keyed one, two
        // spellings (#2612), on the same pill, and its list key's
        // (#2974) by its edge.
        "Commands/PocketRefusal.swift": 4,
        // `run_shortcut`'s unknown-name pill (#3526), on the same
        // Core-drawn overlay.
        "Commands/KiwiCore+RunShortcut.swift": 1,
        // The three marks' VoiceOver names (#1799, #2446), with
        // the plate's glyph images since #2671.
        "Borders/StickyMarkOverlay+Glyphs.swift": 3,
        // The overflow mark's VoiceOver name, one key per direction
        // (#2235); the mark is drawn by Core.
        "App/KiwiCore+OverflowMarks.swift": 4,
        // The cell plate's two window-button actions (#3854),
        // VoiceOver's names for them; Core draws the plate.
        "Borders/CellPlateView.swift": 2,
        // The pocket plate's VoiceOver name (#2678); Core draws it.
        "App/KiwiCore+PocketPlate.swift": 1,
        // An empty Pocket's peek copy (#2941): its header, lines
        // and two Settings rows, drawn by Core's peek, and the
        // `pocket` command's label its no-key line names.
        "App/KiwiCore+PocketEmpty.swift": 8,
        // The Space Bar's item labels and a11y strings, and the
        // App Bar's a11y labels (#901, a float's two #1826), drawn
        // by Core; one Space
        // Bar call is the layer item's label (#1169).
        "Bar/AppBarItemView.swift": 5,
        "Bar/SpaceBarItemView+Collapse.swift": 3,
        // The Space's announced name: held (#1507), temporary (#1790),
        // tiling off (#3008).
        "Bar/SpaceBarItemView+Marker.swift": 7,
        "Bar/SpaceBarOverlay+FrontApp.swift": 2,
        // The lineup cell's hover name, VoiceOver label and list
        // (#4230), all drawn or spoken by Core's own view.
        "Bar/SpaceBarLineupView.swift": 3,
        "App/KiwiCore+SpaceBarLineup.swift": 1,
        // A glyph target's VoiceOver name and each side's `+n`
        // target's (#1528).
        "Bar/SpaceBarItemView+Targets.swift": 3,
        // and the pocket menu's keyed row (#2923).
        "Bar/SpaceBarWindowMenu.swift": 3,
        // The hover peek's "N more" line, which Core draws (#1946).
        "Bar/BarPeekBody+More.swift": 1,
        // The pocket list's Pocket Keys header, which Core draws
        // (#2923).
        "Bar/BarPeekBody+Parts.swift": 1,
        // The shelf's overflow counts, a button each for VoiceOver
        // (#1517): before and after.
        "Bar/ShelfCountView.swift": 2,
        // A hidden shelf's handle: its bar and its state, and
        // the App Bar's window count, for VoiceOver (#761, #2567).
        "Bar/ShelfHandleView.swift": 6,
        // The bars' right-click menus (#1518), which Core draws:
        // their rows, VoiceOver's name for a nested row, and the
        // Layout menu's words under the keys Settings' own names
        // use — the status item passes its words in, so none of
        // these crosses into the GUI.
        "App/KiwiCore+BarMenus.swift": 8,
        // The window rows of the same menus (#1518): Core draws
        // them, and no word crosses into the GUI. 15 with #3184: the
        // Pocket row's path names the Built-in part.
        "App/KiwiCore+BarWindowMenus.swift": 15,
        // A Space chip's New Space and Delete Space rows and why a
        // Delete is greyed (#1790), on the same Core-drawn menu. 14
        // with New Lineup's row and its reasons (#4234).
        "App/KiwiCore+SpaceChipLifecycle.swift": 14,
        // The name a temporary lineup is made with (#4234): data the
        // lineup carries, as a file's name would be.
        "Commands/KiwiCore+NewLineup.swift": 2,
        // The window actions' refusal pills (#1518), which Core
        // draws on the window, as the resize pills are — and Jump
        // to window's Bring here refusal (#1875), move_here's
        // two (#1513), a move into the window's own Space, the
        // swap verbs' per-state refusals (#2885), Move here's
        // full-screen one, a full-screen window's Desktop move
        // (#2888), a screen move onto a full-screen screen
        // (#3117), a full-screen window's Space move (#3119), a
        // swap whose Space lies on another screen (#2884), a cell
        // plate's minimize button refused (#3854) and a Desktop
        // move of an app with several windows (#3943).
        "Commands/WindowActionRefusal.swift": 23,
        // KiwiVision's out-of-reach pill (#2103 ruling 16) and a lens
        // notice (#3122), one frame for an app named and one for
        // an app only its id names (#3276).
        "App/KiwiCore+VisionReach.swift": 4,
        // A bar shortcut's refusal pill (#761), drawn beside the
        // shelf.
        "App/KiwiCore+ShelfRevealCue.swift": 10,
        // A column shortcut where shared columns are off, one key
        // per direction (#4619), on the pill Core draws.
        "Commands/KiwiCore+ScrollColumns.swift": 2,
        // A Hyper press with nothing to do (#2480), on the pill
        // Core draws.
        "App/KiwiCore+HyperBarePress.swift": 1,
        // A refused Maximize (#2448, #3036), a Height or Width a
        // Monocle tile refuses with the layout's name (#3090), and a
        // press KiwiVision's fill would hide (#3064), on the pill
        // Core draws.
        "App/KiwiCore+Maximize.swift": 4,
        // A lens's default reminder, on the hold pill Core draws
        // (#2103 ruling 42a).
        "App/KiwiCore+VisionHold.swift": 1,
        "Bar/BarMenu.swift": 3,
        "Bar/LayoutModeRows.swift": 8,
    ]

    /// `L(` preceded by an identifier character is a different
    /// symbol, not the routing function — `URL(` is the one that
    /// bites, and a plain substring count would score it.
    private func localizationCalls(in source: String) -> Int {
        var total = 0
        var previous: Character?
        var iterator = source.startIndex
        while iterator < source.endIndex {
            let character = source[iterator]
            let next = source.index(after: iterator)
            if character == "L", next < source.endIndex,
                source[next] == "("
            {
                let isSuffix =
                    previous?.isLetter == true
                    || previous?.isNumber == true
                    || previous == "_"
                if !isSuffix { total += 1 }
            }
            previous = character
            iterator = next
        }
        return total
    }

    @Test("Only the allowlisted Core files call L()")
    func localizationCallsStayInsideTheAllowlist() throws {
        var counts: [String: Int] = [:]
        let root = coreRoot
        let prefix = root.path + "/"
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let hits = localizationCalls(in: source)
            guard hits > 0 else { continue }
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            counts[key, default: 0] += hits
        }
        for (file, count) in counts.sorted(by: { $0.key < $1.key }) {
            let unlisted =
                "\(file) calls L() \(count) time(s); return "
                + "structure and render it at the GUI boundary "
                + "(see ConfigIssueText), or justify and re-pin "
                + "the count here"
            #expect(
                allowed[file] == count,
                Comment(rawValue: unlisted)
            )
        }
        // The inverse: a vanished call makes its entry
        // unfalsifiable, and a mistyped root would otherwise pass
        // vacuously with zero hits everywhere.
        for (file, expected) in allowed {
            let vanished =
                "\(file) no longer calls L() \(expected) "
                + "time(s) — drop or re-pin its allowlist entry"
            #expect(
                counts[file] == expected,
                Comment(rawValue: vanished)
            )
        }
    }

    @Test("The needle ignores identifiers ending in L")
    func needleIgnoresSuffixMatches() {
        // Proves the guard cannot fail OPEN on the common case:
        // `URL(` outnumbers `L(` in this tree, and a substring
        // count would have scored every one of them.
        #expect(localizationCalls(in: "URL(string: x)") == 0)
        #expect(localizationCalls(in: "myL(1)") == 0)
        #expect(localizationCalls(in: "L(\"k\", \"E\")") == 1)
        #expect(localizationCalls(in: "return L(a) + L(b)") == 2)
    }
}
