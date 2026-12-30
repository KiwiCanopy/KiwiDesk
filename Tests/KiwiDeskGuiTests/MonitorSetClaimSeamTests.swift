import Foundation
import Testing

@testable import KiwiDeskCore

/// Who may take a screen combination from a profile (#1530).
///
/// A claim strips other profiles' files, so it must happen only
/// at the doors the owner ruled: a save or create of the live
/// arrangement, a load, and the Profiles page's pick. Those doors
/// share one home, `KiwiCore+MonitorSetClaim.swift`, which is the
/// only Core file that may spell `profiles.claim(`. The negative
/// half is the point: a claim reached from boot or the
/// monitor-change matching would rewrite a user's hand-edited
/// profiles at start-up — so the doors' CALLERS are a census too,
/// since a door called from the wrong file strips just as well.
@Suite(
    "A combination is claimed only at the ruled doors (#1530)",
    .tags(.census)
)
struct MonitorSetClaimSeamTests {
    private var coreRoot: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDeskCore")
    }

    private let claimDoors =
        "Profiles/KiwiCore+MonitorSetClaim.swift"

    @Test("profiles.claim( is spelled only in the claim doors")
    func claimHasOneHome() throws {
        let root = coreRoot
        let prefix = root.path + "/"
        var counts: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let hits = source.occurrences(of: "profiles.claim(")
            guard hits > 0 else { continue }
            let key =
                file.path.hasPrefix(prefix)
                ? String(file.path.dropFirst(prefix.count))
                : file.path
            counts[key] = hits
        }
        let stray =
            "profiles.claim( is named outside the claim doors; a "
            + "claim rewrites other profiles, so only a save, a "
            + "load or the Profiles page's pick may take one — "
            + "never boot or monitor-change matching (#1530)"
        // The save tail's, and the load's and pick's shared
        // hand-over.
        #expect(counts == [claimDoors: 2], Comment(rawValue: stray))
    }

    /// Who may call a door that claims, per file over both trees,
    /// declarations included. A new caller registers here with
    /// its reason — and one on the boot or monitor-change path is
    /// the defect this suite exists for, not an entry.
    private let doorCallers: [String: [String: Int]] = [
        "loadProfile(named:": [
            // The `load_profile` arm, and the one Settings Load
            // the Profiles row and the header's not-loaded line
            // share (#1393), with the model's call into Core.
            "KiwiCore+Profiles.swift": 1,
            "ProfileLoadButton.swift": 1,
            "SettingsModel+Profiles.swift": 1,
            // KiwiHub's profile pick (#2309).
            "JumpPanelController+View.swift": 1,
            // The tour's Continue onto the starter (#3294): an
            // explicit load the user chose on the Spaces step.
            "KiwiCore+TourStart.swift": 1,
            // The New Screen Setup window's Use (#3648), after it
            // stores the numbers the window showed.
            "KiwiCore+NewScreenArrangement.swift": 1,
        ],
        "useForNewScreens(": [
            // Declaration: the window's Use, a deliberate act that
            // takes the connected setup from any holder (#3648).
            "KiwiCore+NewScreenArrangement.swift": 1,
            // New Profile…, Using what it made.
            "KiwiCore+NewScreenSetup.swift": 1,
            // The window's primary button.
            "NewScreenSetupModel+Answers.swift": 1,
        ],
        "storeForNewScreens(": [
            // Declaration, and Use past its stored-arrangement
            // refusal (#3644 ▸ ruling 2026-12-03).
            "KiwiCore+NewScreenArrangement.swift": 2,
            // Copy…, whose copy places its own Spaces.
            "KiwiCore+NewScreenSetup.swift": 1,
        ],
        "copyForNewScreens(": [
            "KiwiCore+NewScreenSetup.swift": 1,
            "NewScreenSetupModel+Answers.swift": 1,
        ],
        "newProfileForNewScreens(": [
            "KiwiCore+NewScreenSetup.swift": 1,
            "NewScreenSetupModel+Answers.swift": 1,
        ],
        "claimMonitorSet(": [
            // Declaration.
            "KiwiCore+MonitorSetClaim.swift": 1,
            // The New Screen Setup window's Use of the live
            // profile, taken in place (#3648).
            "KiwiCore+NewScreenArrangement.swift": 1,
            // The Profiles page's `+` pick, and its verb (#4360).
            "SettingsModel+ScreenSetups.swift": 1,
            "KiwiCore+ProfileFileCommands.swift": 1,
        ],
        "persistProfile(": [
            // The `save_profile` arm.
            "KiwiCore+SaveProfileCommand.swift": 1,
            // Its declaration over the one writer's, and the draft
            // commit's call. Keep writes layouts alone and claims
            // nothing (#1790, `keepLayouts`).
            "KiwiCore+PersistProfile.swift": 4,
            // New Profile… in the New Screen Setup window (#3648).
            "KiwiCore+NewScreenSetup.swift": 1,
            // KiwiHub's Save as New (#2359), past the command so a
            // failed claim keeps its type (#4119).
            "KiwiCore+LayoutPicker.swift": 1,
        ],
        "commitDraft(": [
            // Declaration, and the Settings Save (#4072).
            "KiwiCore+PersistProfile.swift": 1,
            "SettingsModel+Profiles.swift": 1,
            // The popover's own private function, no door.
            "TitlePatternPopover.swift": 1,
        ],
        "saveProfile(": [
            // The one write door (#1249) and its callers: the two
            // persist arms and a built-in's materialization.
            "KiwiCore+ProfileSpaces.swift": 1,
            "KiwiCore+PersistProfile.swift": 2,
            "KiwiCore+ApplyStandard.swift": 1,
        ],
        "claimLiveSet(": [
            // Declaration, and `saveProfile`'s tail.
            "KiwiCore+MonitorSetClaim.swift": 1,
            "KiwiCore+ProfileSpaces.swift": 1,
        ],
        "settleSharedSets(": [
            // The one-time settle (#1530): the manager's pass and
            // its declaration, the core's wrapper, and the two
            // crossings — the format crossing in `loadConfig` and a
            // restore. Never a per-boot caller.
            "ProfileManager+Settle.swift": 1,
            "KiwiCore+MonitorSetClaim.swift": 2,
            "KiwiCore+Config.swift": 1,
            "KiwiCore+BackupRestore.swift": 1,
        ],
        "storeDefaultSetup(": [
            // Declaration, and the one monitor-change caller: a
            // count's default loaded for a settled screen report takes
            // the setup nobody holds, stripping nothing (#3648, ruled).
            "KiwiCore+DefaultSetup.swift": 1,
            "KiwiCore+MonitorChange.swift": 1,
        ],
        "materializeStandard(": [
            // Declaration and the preset's apply.
            "KiwiCore+ApplyStandard.swift": 2,
            // The Starter's restore (#3754): an explicit load the
            // user confirmed on the Profiles page's Built-in row.
            "KiwiCore+StarterRestore.swift": 1,
        ],
        "restoreStarter(": [
            "KiwiCore+StarterRestore.swift": 1,
            // The confirm, its declaration and Core's call.
            "SettingsModel+StarterRestore.swift": 3,
            // `restore_starter`, CLI only (#4360).
            "KiwiCore+ProfileFileCommands.swift": 1,
        ],
        "applyStandard(": [
            "KiwiCore+ApplyStandard.swift": 1,
            // The tour's Continue onto a preset (#3294).
            "KiwiCore+TourStart.swift": 1,
            // The one boot caller: the first-run Starter seed,
            // which `loadConfig` calls only with no profile saved
            // (`seedStarterProfile`), so its claim has no sibling
            // to strip.
            "KiwiCore+StarterSeed.swift": 1,
        ],
    ]

    @Test("The claiming doors have a census of callers")
    func doorCallersAreCounted() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources")
        let files = try SourceScan.censusSources(under: root)
        #expect(!files.isEmpty)
        // Keyed by name, so two same-named files must not exist:
        // one would hide the other's count.
        let names = files.map(\.lastPathComponent)
        #expect(Set(names).count == names.count)
        // Whitespace-stripped, so a call wrapped after its `(`
        // still counts.
        let sources = try files.map {
            (
                $0.lastPathComponent,
                SourceScan.stripComments(
                    try String(contentsOf: $0, encoding: .utf8)
                ).filter { !$0.isWhitespace }
            )
        }
        for (door, allowed) in doorCallers {
            let needle = door.filter { !$0.isWhitespace }
            var counts: [String: Int] = [:]
            for (name, source) in sources {
                let hits = source.occurrences(of: needle)
                if hits > 0 { counts[name] = hits }
            }
            #expect(
                counts == allowed,
                Comment(
                    rawValue:
                        "\(door) gained or lost a caller; a door "
                        + "that claims takes a monitor set from "
                        + "other profiles, so register the caller "
                        + "with its reason — never one on the boot "
                        + "or monitor-change path (#1530)"
                )
            )
        }
    }

    /// The save tail is `saveProfile`'s, so every activating write
    /// (Keep, Settings Save, `save_profile`, a create, a preset)
    /// claims through it rather than each caller remembering to.
    @Test("The one profile write door claims")
    func saveDoorClaims() throws {
        let file = coreRoot.appendingPathComponent(
            "Profiles/KiwiCore+ProfileSpaces.swift"
        )
        let source = SourceScan.stripComments(
            try String(contentsOf: file, encoding: .utf8)
        )
        let open = try #require(
            source.range(of: "func saveProfile(")
        )
        let close = try #require(
            source.range(
                of: "\n    }\n",
                range: open.upperBound..<source.endIndex
            )
        )
        let body = source[open.upperBound..<close.lowerBound]
        #expect(!body.isEmpty)
        #expect(body.contains("claimLiveSet(heldBy: profile)"))
    }

    /// Settings, KiwiHub and the Config Issues panel take Core's
    /// throwing doors: a string command drops its answer (#4089).
    @Test("no Settings or panel control loads or deletes by command")
    func noCommandDoors() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let files = try SourceScan.censusSources(under: root)
        #expect(!files.isEmpty)
        var delete = 0
        for file in files {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            .filter { !$0.isWhitespace }
            #expect(!source.contains("execute(\"load_profile\""))
            #expect(!source.contains("execute(\"delete_profile\""))
            delete += source.occurrences(
                of: "configIssues.model.deleteProfile(name,in:core)"
            )
        }
        #expect(delete == 1)
    }

    /// Who may add a setup to a profile (#3644). A setup of a count
    /// the profile does not know makes that count known with no
    /// arrangement, so each caller asks `knows(count:)` first, or
    /// is a door a ruling lets admit a count, with its arrangement.
    /// A new caller registers here with which it is. The scan reads
    /// both source trees by spelling, so another type's `upsert(` is
    /// listed too; whether a caller's guard holds is review's.
    @Test("a profile's setups are added only at the counted doors")
    func upsertCallersAreCensused() throws {
        let root = coreRoot.deletingLastPathComponent()
        let prefix = root.path + "/"
        var counts: [String: Int] = [:]
        for file in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            // `.admit(count:` adds a count with no setup (#3644).
            let hits =
                source.occurrences(of: ".upsert(")
                + source.occurrences(of: ".admit(count:")
            guard hits > 0 else { continue }
            counts[String(file.path.dropFirst(prefix.count))] = hits
        }
        let profiles = "KiwiDeskCore/Profiles/"
        let expected = [
            // A renumber of a set the profile already holds.
            profiles + "KiwiCore+ProfileEdit.swift": 1,
            // A Save, one of the three doors that admit a count
            // (#3644): its setup, or the count alone on screens
            // another profile holds.
            profiles + "KiwiCore+PersistProfile.swift": 2,
            // A count's default, behind `knows(count:)`.
            profiles + "KiwiCore+DefaultSetup.swift": 1,
            // The load's and pick's hand-over, its callers behind
            // `knows(count:)`; and the pick's admission of a count,
            // one of the three doors that admit one (#3768).
            profiles + "KiwiCore+MonitorSetClaim.swift": 2,
            // The New Screen Setup window's Use, a door that admits
            // a count (#3644).
            profiles + "KiwiCore+NewScreenArrangement.swift": 1,
            // The Starter's restore keeps the counts its file knew
            // (#3754), a count with no setup of its own.
            profiles + "KiwiCore+StarterRestore.swift": 1,
            // A tracked window's record, never a profile's setup.
            "KiwiDeskCore/State/StateCoordinator+WindowCreated.swift": 1,
        ]
        #expect(!counts.isEmpty)
        #expect(counts == expected, "upsert( callers: \(counts)")
    }
}
