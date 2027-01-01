import Foundation
import Testing

/// Who opens the user motion scope (#804 ▸ Ruling 1). An entry
/// point a KiwiDesk control drives — a Settings action, the quick
/// menu, the tour, a bar click, menu row or drop, a window drag,
/// a scroll gesture — runs its work inside `withUserMotion`; a
/// hotkey and a hold-glide step are read through their own flags.
/// Anything else is ambient, and once the input-quiescence gate
/// lands an entry point missing here makes the user wait for a
/// quiet mouse after their own click. So the map below is the
/// control: per file, today's exact count, with the reason. The
/// CLI/IPC socket is deliberately absent — it is ambient by ruling.
///
/// The scope itself is written in one home: `KiwiCore+MotionCause`
/// (the door and the deferred re-establishment).
///
/// Stated limits: the GUI clause knows the doors it lists, so a new
/// door is review's until listed; a door inside an escaping hop in
/// a scoped body (`DispatchQueue.main.async`, `Task`) reads as
/// scoped though it runs outside; and Core's own wiring is held by
/// the opener counts alone, so a new bar, drag or scroll closure
/// that never opens the scope is review's; and the body's brace
/// walk counts a brace inside a string literal. Counts are per
/// file, so a swap inside one file passes the opener clause; a
/// door reached through a renamed receiver, or the scope reached
/// through `applier` held in a local, is unseen.
@Suite("Motion scope census (#804)", .tags(.census))
struct MotionScopeCensusTests {
    private static let sources = SourceScan.repoRoot(
        from: #filePath
    ).appendingPathComponent("Sources")

    /// Path under `Sources` → spellings of `withUserMotion`, a
    /// trailing-closure call included.
    private static let openers: [String: Int] = [
        // The door's own declaration.
        "KiwiDeskCore/App/KiwiCore+MotionCause.swift": 1,
        // App Bar and Space Bar clicks, the divider drag, the App
        // Bar reorder drop.
        "KiwiDeskCore/App/KiwiCore+Bootstrap.swift": 4,
        // The echo of KiwiDesk's own focus raise finishing the
        // command's pan in a focus-driven layout.
        "KiwiDeskCore/App/KiwiCore+FocusEvents.swift": 1,
        // A Space Bar glyph pick, and a bar list row's pick — a
        // peek row's or a window menu row's (#1946).
        "KiwiDeskCore/App/KiwiCore+SpaceBarClick.swift": 2,
        // Every bar menu row's action.
        "KiwiDeskCore/App/KiwiCore+BarMenus.swift": 1,
        // The view picker's layout apply (#2229) and its Save as New
        // Profile… (#2359).
        "KiwiDeskCore/App/KiwiCore+LayoutPicker.swift": 2,
        // KiwiHub's profile load (#2309, #4089).
        "KiwiDesk/Jump/JumpPanelController+View.swift": 1,
        // The quick menu's tiling row (#3008): a resume moves
        // windows.
        "KiwiDesk/AppDelegate+TilingRow.swift": 1,
        // Jump to window's Jump and Bring here (#1875).
        "KiwiDeskCore/App/KiwiCore+JumpActions.swift": 2,
        // KiwiHub's Applications row opens an app (#3704).
        "KiwiDeskCore/App/KiwiCore+JumpOpenApp.swift": 1,
        "KiwiDeskCore/App/KiwiCore+JumpNewWindow.swift": 1,
        // KiwiHub's Swap here (#2885), the Space overview's drop (#4528).
        "KiwiDeskCore/App/KiwiCore+JumpSwap.swift": 1,
        "KiwiDeskCore/App/KiwiCore+OverviewDrop.swift": 1,
        // KiwiHub's Spaces side sends its verbs through one
        // scoped door (#1229).
        "KiwiDeskCore/App/KiwiCore+DesktopOverviewMoves.swift": 1,
        // A gesture binding's run: the scroll tap's, the touch
        // reader's and a bound mouse button's (#1656, #1873, #3199,
        // #3281).
        "KiwiDeskCore/App/KiwiCore+GestureRunner.swift": 3,
        // Hover focus (#1869), the modifier grab's every phase (#2447).
        "KiwiDeskCore/App/KiwiCore+HoverFocus.swift": 1,
        "KiwiDeskCore/Tiling/KiwiCore+ModifierGrab.swift": 1,
        // The window drag: its moves and its drop, a live display
        // crossing, the Space Bar spring switch.
        "KiwiDeskCore/Tiling/KiwiCore+Drag.swift": 2,
        "KiwiDeskCore/Tiling/KiwiCore+DragCrossing.swift": 1,
        "KiwiDeskCore/Bar/KiwiCore+SpaceBarDrop.swift": 1,
        // Config Issues' reload and its delete.
        "KiwiDesk/AppDelegate+DashboardAdopters.swift": 1,
        "KiwiDesk/ConfigIssuesWindow.swift": 1,
        // The tour's shelf paint and its revert.
        "KiwiDesk/AppDelegate+OnboardingLooks.swift": 2,
        // The tour's bar visibility pick and its revert (#2515).
        "KiwiDesk/AppDelegate+OnboardingBars.swift": 2,
        // Settings: Save and its config reload, load, delete, a
        // restore, a reset, an app-wide change, a claim, a
        // stored-profile edit, the Lua editor's apply.
        "KiwiDesk/Settings/SettingsModel+Profiles.swift": 4,
        // The tour's Start with: a Continue, a replace and its
        // Revert (#3294).
        "KiwiDesk/AppDelegate+OnboardingStart.swift": 3,
        "KiwiDesk/Settings/SettingsModel+Globals.swift": 1,
        "KiwiDesk/Settings/SettingsModel+ProfileOverrides.swift": 1,
        "KiwiDesk/Settings/SettingsModel+Backup.swift": 1,
        "KiwiDesk/Settings/SettingsModel+Reset.swift": 1,
        // Keep the Folder's replaces the setup and retiles (#2324).
        "KiwiDesk/Settings/SettingsModel+Sync.swift": 1,
        "KiwiDesk/Settings/SettingsModel+AppWide.swift": 1,
        // The lens page's Save writing its lenses (#2103).
        "KiwiDesk/Settings/SettingsModel+Lenses.swift": 1,
        // A look switch picked on a profile's page.
        "KiwiDesk/Settings/SettingsModel+LookReach.swift": 1,
        // A Desktop binding edit's write, which loads a rebound
        // Desktop's profile (#2324).
        "KiwiDesk/Settings/SettingsModel+Refresh.swift": 1,
        "KiwiDesk/Settings/SettingsModel+ScreenSetups.swift": 1,
        "KiwiDesk/Settings/SettingsModel+ForgetSetup.swift": 1,
        // The Built-in card's Restore (#3754), which loads the Starter.
        "KiwiDesk/Settings/SettingsModel+StarterRestore.swift": 1,
        "KiwiDesk/Settings/SettingsModel+Persistence.swift": 1,
        // A live row's ↺ and the pill's Revert, which apply stored
        // values live (#2411).
        "KiwiDesk/Settings/SettingsDiffRowSource+Live.swift": 2,
    ]

    @Test("Every user-scope opener is listed, and the list is exact")
    func openersAreRuled() throws {
        let found = try Self.counts(of: "withUserMotion")
        #expect(found.count > 10, "the scan reached too few files")
        for (file, count) in found.sorted(by: { $0.key < $1.key }) {
            let note =
                "\(file) opens the user motion scope \(count) "
                + "time(s) — rule it here (#804)"
            #expect(Self.openers[file] == count, Comment(rawValue: note))
        }
        for (file, count) in Self.openers where found[file] == nil {
            let note =
                "\(file) no longer opens the scope (\(count) listed)"
            Issue.record(Comment(rawValue: note))
        }
    }

    /// The raw scope is reached only by the reader, the door and
    /// the deferred re-establishment, so a cause cannot be forged
    /// at a call site — counted by the property, which an alias
    /// still spells.
    @Test("The scope is entered in its one home")
    func scopeHasOneHome() throws {
        let found = try Self.counts(of: "applier.motion")
        #expect(
            found == ["KiwiDeskCore/App/KiwiCore+MotionCause.swift": 5]
        )
        // The app-act attribution has one door and one caller,
        // the event retile (#2187); a folded pass reaches the
        // same door by its press (#4017).
        let acts = try Self.counts(of: "withAppActMotion(")
        #expect(
            acts == [
                "KiwiDeskCore/App/KiwiCore+MotionCause.swift": 1,
                "KiwiDeskCore/App/KiwiCore+ResyncFold.swift": 1,
            ]
        )
        let presses = try Self.counts(of: "withAppActPress(")
        #expect(
            presses == [
                "KiwiDeskCore/App/KiwiCore+MotionCause.swift": 2,
                "KiwiDeskCore/App/KiwiCore+ResyncFold.swift": 1,
            ]
        )
        // The gate's reading is wired once, to the one fold.
        let wired = try Self.counts(of: "applier.cause =")
        #expect(
            wired == ["KiwiDeskCore/App/KiwiCore+MotionCause.swift": 1]
        )
    }

    /// Every layout pass asks the gate: it is asked in the one
    /// retile door, and the engine's pass is driven from nowhere
    /// else, so no pass can lay windows out around it (#804).
    @Test("Every layout pass asks the gate")
    func passesAskTheGate() throws {
        let asks = try Self.counts(of: "motionGate.admit(")
        #expect(asks == ["KiwiDeskCore/App/KiwiCore+Retile.swift": 1])
        let passes = try Self.counts(of: "tiler.retile(")
        #expect(passes == ["KiwiDeskCore/App/KiwiCore+Retile.swift": 2])
    }

    /// An ambient direct write owes through the one door (#2627):
    /// the detected float's placement and the re-anchor's direct
    /// arm (#2628), each paid in the pass before it lays out.
    @Test("ambient direct writes owe through the one door")
    func directWritesOweThroughTheDoor() throws {
        let owes = try Self.counts(of: "oweAmbientWrite(.")
        #expect(
            owes == [
                "KiwiDeskCore/App/KiwiCore+FloatPlacementHold.swift": 1,
                "KiwiDeskCore/App/KiwiCore+FloatReanchor.swift": 1,
                "KiwiDeskCore/App/KiwiCore+RestoreHold.swift": 1,
            ]
        )
        let gate = try Self.counts(of: "motionGate.owe(")
        #expect(
            gate == ["KiwiDeskCore/App/KiwiCore+FloatPlacementHold.swift": 1]
        )
        let pays = try Self.counts(of: "\n        payOwedWrites()")
        #expect(pays == ["KiwiDeskCore/App/KiwiCore+Retile.swift": 1])
        let reanchors = try Self.counts(of: "reanchorFloat(id, to: space)")
        #expect(
            reanchors["KiwiDeskCore/App/KiwiCore+FloatPlacementHold.swift"]
                == 1
        )
        // The re-anchor owes inside its direct arm, ahead of the write.
        let arm = SourceScan.stripComments(
            try String(
                contentsOf: Self.sources.appendingPathComponent(
                    "KiwiDeskCore/App/KiwiCore+FloatReanchor.swift"
                ),
                encoding: .utf8
            )
        )
        let opens = try #require(
            arm.range(
                of: "if window.isSticky || !window.isFloating && !hasCapture {"
            )
        )
        let owe = try #require(
            arm.range(
                of: "if oweAmbientWrite(.reanchor, for: id) { return false }"
            )
        )
        let writes = try #require(arm.range(of: "tiler.applyFrame("))
        #expect(opens.upperBound <= owe.lowerBound)
        #expect(owe.upperBound <= writes.lowerBound)
        // The replay writes a tracked window only through its owe.
        let replay = try Self.counts(of: "writeRestoredFrame(record")
        #expect(replay == ["KiwiDeskCore/App/KiwiCore+Restore.swift": 1])
        #expect(try Self.counts(of: "setFrame(record.").isEmpty)
    }

    /// Core doors that move windows when the GUI calls them.
    private static let motionDoors = [
        "execute", "loadConfig", "saveGuiConfig",
        "applyProfileScopedState", "applyStandard", "restoreSetup",
        "restoreShelf", "paintShelf", "setBarVisibility",
        "restoreBarVisibility", "reapplyIfInEffect",
        "resetAllSettings", "claimMonitorSet", "commitSharedLook",
        "setAppWide", "rewriteSidecarBindings", "revertUnsavedLive",
        "commitDraft",
        "restoreStarter", "loadProfile", "deleteProfile",
    ]

    /// GUI call sites of a motion door left outside the scope on
    /// purpose, by file and door → count, each with its reason.
    /// Empty: a call that moves nothing still costs nothing scoped,
    /// and a door named here would hide a sibling call behind it.
    private static let unscopedDoors: [String: Int] = [:]

    /// The omission half the opener count cannot see: a GUI call
    /// of a door that moves windows sits inside a `withUserMotion`
    /// closure, or is ruled above.
    @Test("Every GUI motion door runs inside the user scope")
    func guiDoorsAreScoped() throws {
        let gui = Self.sources.appendingPathComponent("KiwiDesk")
        let prefix = Self.sources.path + "/"
        let doors = Self.motionDoors.joined(separator: "|")
        let call = try NSRegularExpression(
            pattern: #"\bcore\??\.(\#(doors))(?:\(|\s*\{)"#
        )
        var unscoped: [String: Int] = [:]
        var reached = 0
        for file in try SourceScan.censusSources(under: gui) {
            let text = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let chars = Array(text.utf16)
            let regions = Self.scopeRegions(in: chars)
            let range = NSRange(location: 0, length: chars.count)
            for match in call.matches(in: text, range: range) {
                reached += 1
                let at = match.range.location
                guard !regions.contains(where: { $0.contains(at) })
                else { continue }
                let door = (text as NSString).substring(
                    with: match.range(at: 1)
                )
                let path = String(file.path.dropFirst(prefix.count))
                unscoped["\(path) \(door)", default: 0] += 1
            }
        }
        #expect(reached > 15, "the scan reached too few door calls")
        #expect(
            unscoped == Self.unscopedDoors,
            "unscoped GUI motion doors: \(unscoped) (#804)"
        )
    }

    /// The brace-balanced body after each `withUserMotion`.
    private static func scopeRegions(
        in chars: [UInt16]
    ) -> [Range<Int>] {
        let needle = Array("withUserMotion".utf16)
        let open = UInt16(UInt8(ascii: "{"))
        let close = UInt16(UInt8(ascii: "}"))
        var regions: [Range<Int>] = []
        var index = 0
        while index + needle.count <= chars.count {
            guard Array(chars[index..<index + needle.count]) == needle
            else {
                index += 1
                continue
            }
            // The body must follow the name, past only blanks, a
            // `(` or a `try`: a brace-less call scopes no block.
            var cursor = index + needle.count
            var gap = ""
            while cursor < chars.count, chars[cursor] != open {
                gap.append(Character(UnicodeScalar(chars[cursor])!))
                cursor += 1
            }
            let filler = gap.replacingOccurrences(of: "try", with: "")
                .filter { !" \n\t(".contains($0) }
            guard filler.isEmpty, cursor < chars.count else {
                index += needle.count
                continue
            }
            var depth = 0
            let start = cursor
            while cursor < chars.count {
                if chars[cursor] == open { depth += 1 }
                if chars[cursor] == close {
                    depth -= 1
                    if depth == 0 { break }
                }
                cursor += 1
            }
            regions.append(start..<cursor)
            index += needle.count
        }
        return regions
    }

    private static func counts(
        of needle: String
    ) throws -> [String: Int] {
        let prefix = sources.path + "/"
        var found: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: sources) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let count = source.components(separatedBy: needle).count - 1
            guard count > 0 else { continue }
            found[String(file.path.dropFirst(prefix.count))] = count
        }
        return found
    }
}
