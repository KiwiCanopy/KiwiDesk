import Foundation
import Testing

@testable import KiwiDesk

/// The refusal cue seam's builder and door censuses (#1261, #1255):
/// an extension of the one suite, so a citation names it.
extension RefusalCueSeamTests {
    /// Whose floor a minimum pill names is derived by the
    /// builders, never handed in (#1261): every `appBound:` the
    /// builders' file spells is the one derivation's call, save
    /// macOS's statement that a size cannot be set (#2994), and
    /// no builder takes the verdict as a parameter. Derived
    /// rather than pinned (#1021) — whatever the builders
    /// number, each verdict is that call.
    @Test("a minimum pill's verdict is derived or macOS's statement")
    func appBoundIsDerivedByTheBuilders() throws {
        let pill = try Self.core("App/KiwiCore+ResizeRefusals.swift")
        let funnel = try Self.core("App/KiwiCore+SizeLimitPill.swift")
        let verdicts = pill.occurrences(of: "appBound:")
        #expect(verdicts > 0)
        // macOS's statement is the one verdict with no derivation (#2994).
        let stated = pill.occurrences(of: "appBound:true")
        #expect(stated == 1)
        // Its sound stays the funnel's, gated on the drawing.
        let report = try Self.core("Commands/KiwiCore+FixedSize.swift")
        #expect(!report.contains("soundPanelRefusal"))
        #expect(!report.contains("soundRefusal"))
        #expect(
            funnel.contains("keys.isFiring||tiler.applier.fixedSizeDoor")
        )
        #expect(
            verdicts
                == pill.occurrences(of: "appBound:minimumIsAppBound(")
                + stated,
            Comment(
                rawValue: "a builder spelled appBound: from "
                    + "something other than minimumIsAppBound — "
                    + "a call site is answering whose floor bound"
            )
        )
        // The builders may take a FLOOR the clamp adds beside the
        // setting (`raisedBy`), never the verdict itself: no
        // `func refuse…` signature — the text up to its body —
        // declares it.
        var builders = 0
        for piece in pill.components(separatedBy: "funcrefuse")
            .dropFirst()
        {
            let signature = piece.prefix { $0 != "{" }
            builders += 1
            #expect(
                !signature.contains("appBound"),
                Comment(
                    rawValue: "a builder declares appBound: — the "
                        + "verdict must be derived inside it"
                )
            )
        }
        #expect(builders > 0)
    }

    /// The sound-only seam is gone: both of its cases draw now.
    @Test("nothing cues by sound alone any more")
    func noSoundOnlyCue() throws {
        let core = try Self.tree("KiwiDeskCore")
        #expect(!core.contains("cueUnsupportedCommand"))
        // In Core the beep lives in exactly one place, which is
        // what keeps "a sound follows a pill" checkable at all.
        #expect(core.occurrences(of: "NSSound.beep()") == 1)
        // The GUI's beeps refuse nothing: a settings preview,
        // KiwiHub's dead ↩ chord (#2931, `JumpRefusalRowTests`), and
        // the look picker's dead keys: ⌘S off the Current card, and
        // a name Core refuses, which keeps the field open (#3038),
        // and the Space overview's dead keys and refused lineup,
        // whose reason its bottom line shows (#4528).
        let gui = try Self.tree("KiwiDesk")
        let general = try Self.file(
            Self.root.appendingPathComponent(
                "Sources/KiwiDesk/Settings/Sections/"
                    + "GeneralSection+AppWide.swift"
            )
        )
        let hub = try Self.file(
            Self.root.appendingPathComponent(
                "Sources/KiwiDesk/Jump/JumpPanelController+Wiring.swift"
            )
        )
        let picker = try Self.file(
            Self.root.appendingPathComponent(
                "Sources/KiwiDesk/LookPicker/LookPickerController.swift"
            )
        )
        let overview = try ["", "+Closing"].map {
            try Self.file(
                Self.root.appendingPathComponent(
                    "Sources/KiwiDesk/SpaceOverview/"
                        + "SpaceOverviewController\($0).swift"
                )
            )
        }
        #expect(general.occurrences(of: "NSSound.beep()") == 1)
        // Derived from the beeps it names (#2938), so a beep moved
        // to another GUI file breaks the sum.
        let named =
            general.occurrences(of: "NSSound.beep()")
            + hub.occurrences(of: "model.onDeadKey={NSSound.beep()}")
            + picker.occurrences(of: "model.onDeadKey={NSSound.beep()}")
            + overview[0]
            .occurrences(of: "model.onDeadKey={NSSound.beep()}")
            + overview[1].occurrences(
                of: "model.refusal=DesktopsText.lineupReason(block)"
                    + "NSSound.beep()"
            )
        #expect(gui.occurrences(of: "NSSound.beep()") == named)
    }

    /// The door every refusal pill takes draws WITHOUT the sound,
    /// so its callers are named by file: the resize wrapper, whose
    /// own callers offer the sound above, and the window actions'
    /// cue, which lands after any hotkey fire (#1518), and
    /// KiwiVision's out-of-reach cue, which a profile switch draws
    /// rather than a press (#2103 ruling 16), with a lens notice
    /// beside it (#3122). A further caller
    /// would be a refusal silently exempt from `refusal.sound` —
    /// the defect this suite exists to catch. Each file's calls are
    /// counted sounded (`soundIfDrawn(` wrapping the call) and
    /// unsounded apart (#2873), so a dropped wrapper moves one
    /// across and reds; a sound spoken from a `let` the call
    /// returned reads as unsounded, a shape `soundSitsWithTheDrawing`
    /// refuses.
    @Test("the unsounded pill door has its named callers")
    func pillDoorCallersAreNamed() throws {
        let core = Self.root.appendingPathComponent(
            "Sources/KiwiDeskCore"
        )
        var callers: [String: Calls] = [:]
        for file in try SourceScan.censusSources(under: core) {
            let text = try Self.file(file)
            let calls =
                text.occurrences(of: "flashRefusalPill(")
                - text.occurrences(of: "funcflashRefusalPill(")
            let sounded = text.occurrences(
                of: "soundIfDrawn(flashRefusalPill("
            )
            guard calls > 0 else { continue }
            callers[file.lastPathComponent] = Calls(
                sounded: sounded,
                unsounded: calls - sounded
            )
        }
        #expect(
            callers == [
                "KiwiCore+SizeLimitPill.swift": .unsounded(1),
                "KiwiCore+WindowActions.swift": .unsounded(1),
                // The out-of-reach cue and a lens notice (#3122),
                // neither a refusal of a press.
                "KiwiCore+VisionReach.swift": .unsounded(2),
                // A bar's shortcut refused (#761), sounded at the bar
                // alone (#2567).
                "KiwiCore+ShelfRevealCue.swift": .sounded(1),
                // The pocket's refusals — sticky (#2446), an app's
                // own window (#2612), its list's key (#2974).
                "KiwiCore+PocketList.swift": .sounded(1),
                "KiwiCore+Pocket.swift": .sounded(1),
                "KiwiCore+PocketApp.swift": .sounded(1),
                // An unknown Apple Shortcut's name (#3526).
                "KiwiCore+RunShortcut.swift": .sounded(1),
                // A column shortcut while sharing is off (#4619).
                "KiwiCore+ScrollColumns.swift": .sounded(1),
                // A Hyper press with nothing to do (#2480): silent
                // by ruling, on a window or else the shelf.
                "KiwiCore+HyperBarePress.swift": .unsounded(2),
                // Maximize on a floating window (#2448), and a press
                // KiwiVision's fill would hide (#3064): each its
                // only cue, so it announces, unsounded.
                "KiwiCore+Maximize.swift": .unsounded(2),
            ],
            "found: \(callers)"
        )
        // And nothing goes around the door: the Borders primitive
        // is called once in Core, from the door's own body.
        var primitive = 0
        for file in try SourceScan.censusSources(under: core) {
            primitive += try Self.file(file).occurrences(
                of: "borders.flashSizeLimitPill("
            )
        }
        let door = Self.stripped(
            try SourceScan.functionBody(
                of: "flashRefusalPill",
                in: "KiwiCore+SizeLimitPill.swift",
                under: "App"
            )
        )
        #expect(primitive == 1)
        #expect(door.occurrences(of: "borders.flashSizeLimitPill(") == 1)
        // The shelf twin's primitive likewise (#761): once, from its
        // own door's body.
        var shelfPrimitive = 0
        for file in try SourceScan.censusSources(under: core) {
            shelfPrimitive += try Self.file(file).occurrences(
                of: "borders.flashShelfPill("
            )
        }
        let shelfDoor = Self.stripped(
            try SourceScan.functionBody(
                of: "flashRefusalPill",
                in: "KiwiCore+ShelfPill.swift",
                under: "App"
            )
        )
        #expect(shelfPrimitive == 1)
        #expect(shelfDoor.occurrences(of: "borders.flashShelfPill(") == 1)
    }

    /// One file's door calls: wrapped in `soundIfDrawn` or not.
    struct Calls: Equatable, CustomStringConvertible {
        var sounded = 0
        var unsounded = 0

        static func sounded(_ n: Int) -> Calls { Calls(sounded: n) }
        static func unsounded(_ n: Int) -> Calls { Calls(unsounded: n) }

        var description: String { "\(sounded) sounded, \(unsounded) not" }
    }

    /// The funnel's one caller file is the builders' (#1258, #3643):
    /// a refusal built anywhere else is a second door to the
    /// drawing, the bump and the sound.
    @Test("only the builders call the refusal funnel")
    func funnelHasOneCallerFile() throws {
        let core = Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        var callers: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: core) {
            let text = try Self.file(file)
            let calls =
                text.occurrences(of: "cueResizeRefusal(")
                - text.occurrences(of: "funccueResizeRefusal(")
            if calls > 0 { callers[file.lastPathComponent] = calls }
        }
        #expect(callers["KiwiCore+ResizeRefusals.swift", default: 0] > 0)
        #expect(
            Set(callers.keys) == ["KiwiCore+ResizeRefusals.swift"],
            "found: \(callers)"
        )
    }

    /// A weight writer reaches the ratio limit through the one
    /// `cueWeightLimit`, which ends a hold first (#3643); the BSP
    /// verdict is the other reader.
    @Test("the ratio limit is cued from its two doors")
    func ratioLimitHasTwoDoors() throws {
        let core = Self.root.appendingPathComponent("Sources/KiwiDeskCore")
        let doors = ["cueWeightLimit", "cueBspLimit"]
        var bodies = 0
        for name in doors {
            let body = Self.stripped(
                try SourceScan.functionBody(
                    of: name,
                    in: name == "cueWeightLimit"
                        ? "KiwiCore+ResizeRun.swift"
                        : "KiwiCore+ResizeBspPress.swift",
                    under: "Commands"
                )
            )
            bodies += body.occurrences(of: "refuseRatioLimit(")
        }
        var calls = 0
        for file in try SourceScan.censusSources(under: core) {
            let text = try Self.file(file)
            calls +=
                text.occurrences(of: "refuseRatioLimit(")
                - text.occurrences(of: "funcrefuseRatioLimit(")
        }
        #expect(bodies == doors.count)
        #expect(calls == bodies)
    }
}
