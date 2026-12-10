import CoreGraphics
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The diff-row readout's totality net and a behavioural
/// battery (#678 turn 9, Phase 4 shell): every census key that
/// names a model path must NARRATE — a key the readout cannot
/// state would put a change in the count that the panel's list
/// then silently omits, which is exactly the partial-list claim
/// the popover was parked to avoid.
///
/// `@MainActor` because the readout is (`L()` routes through
/// the main-actor locale catalog).
@MainActor
@Suite("Settings value readout")
struct SettingsValueReadoutTests {
    /// Every assertion compares `L()` output to English, so
    /// each test pins the shared manager as its FIRST line —
    /// "System default" resolves the HOST's language
    /// (`ScreenReadoutTests` is the standing idiom).
    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }

    /// The keys the totality net covers: a model path the walk
    /// can book. Membership consults the attribution's own
    /// predicate (`SettingsDraftDiff.namesModelPath`), so the
    /// net and the attribution share ONE key-space instead of
    /// hand-mirrored prefixes.
    private var modelPathKeys: [SettingKey] {
        SettingKey.allCases.filter {
            SettingsDraftDiff.namesModelPath($0.id)
        }
    }

    /// A key that expands per instance: its id names a slot,
    /// or it is one of the LIST keys whose id carries no
    /// bracket but whose narration is membership rows — those
    /// legitimately return [] on equal configs, so each earns
    /// its place here by a mutation in the battery below.
    private func instanced(_ key: SettingKey) -> Bool {
        if key.id.contains("[") { return true }
        return listKeys.contains(key.id)
    }

    private let listKeys: Set<String> = [
        "config.spaces",
        "config.floatRules",
        "config.ignoreRules",
        "config.tileRules",
        "config.layers",
        "config.gesture",
        "config.lineups",
    ]

    @Test("every scalar model-path key narrates on defaults")
    func scalarKeysNarrate() {
        pinEnglish()
        let config = GuiConfig()
        for key in modelPathKeys
        where !instanced(key)
            && !SettingsValueReadout.noReadout.contains(key)
        {
            let rows = SettingsValueReadout.rows(
                for: key,
                old: config,
                new: config
            )
            #expect(
                !rows.isEmpty,
                Comment(rawValue: "\(key.id) narrates nothing")
            )
            for row in rows {
                #expect(
                    !row.label.isEmpty,
                    Comment(rawValue: "\(key.id) has no label")
                )
            }
        }
    }

    @Test("the exemption list stays inside the model-path set")
    func noReadoutIsSubset() {
        let paths = Set(modelPathKeys)
        for key in SettingsValueReadout.noReadout {
            #expect(
                paths.contains(key),
                Comment(
                    rawValue:
                        "\(key.id) is exempt but has no "
                        + "model path to be exempt FROM"
                )
            )
        }
    }

    /// Instanced keys cannot be proven total generically (an
    /// unimplemented arm and a legitimately-empty diff both
    /// return []), so each family is proven on a real
    /// mutation — this battery IS the list, and a NEW
    /// instanced census key joins it in the same change. The
    /// one stated-unbookable residue is `floatRulesPattern`:
    /// the walk cannot produce its leaf (a `[String]` entry
    /// has no `.pattern` leaf), so its edits book under
    /// `config.floatRules`, whose membership diff the arm
    /// re-narrates — no mutation can reach it and none is
    /// faked here.
    @Test("instanced families narrate their mutations")
    func instancedFamiliesNarrate() {
        pinEnglish()
        let clean = GuiConfig()
        var edited = clean

        edited.settings.gapsOverride[SpaceID("mail")] = Gaps()
        expectRows(.gaps(.perSpaceOverride), clean, edited)

        edited = clean
        edited.settings.minWindowSizeOverride[SpaceID("mail")] = 200
        expectRows(.behaviour(.minSizePerSpaceOverride), clean, edited)

        edited = clean
        edited.spaces = [SpaceID("a")]
        edited.spaceModes[SpaceID("a")] = .monocle
        var base = clean
        base.spaces = [SpaceID("a")]
        expectRows(.spaces(.spaceModes), base, edited)

        edited = base
        edited.settings.spaceIcons[SpaceID("a")] = "star"
        expectRows(.spaces(.spaceIcon), base, edited)

        edited = clean
        edited.appRules["com.apple.mail"] = SpaceID("mail")
        expectRows(.appRules(.appRules), clean, edited)

        edited = clean
        edited.floatRules = ["com.apple.calculator"]
        expectRows(.appRules(.floatRules), clean, edited)

        // A screen's own edge (#1948, #3376).
        edited = clean
        edited.settings.spaceBarStyle.edgeOverride["S:1x1"] = .left
        expectRows(.kiwishelf(.spaceBarScreenEdge), clean, edited)
        edited = clean
        edited.settings.appBarStyle.edgeOverride["S:1x1"] = .left
        expectRows(.kiwishelf(.appBarScreenEdge), clean, edited)
        edited = clean
        edited.settings.kiwishelf.pocketEdgeOverride["S:1x1"] = .left
        expectRows(.kiwishelf(.pocketScreenEdge), clean, edited)

        edited = clean
        edited.gesture["default"][GestureKey(.tap5)] = .bound(.family(.space))
        expectRows(.shortcuts(.gestureBindings), clean, edited)

        edited = clean
        edited.settings.placementOverride[SpaceID("a")] =
            .first
        expectRows(
            .behaviour(.placementOverride),
            clean,
            edited
        )

        edited = clean
        edited.profileBindings[.number(2)] = DesktopBinding(
            profile: "Desk",
            desktop: 2
        )
        expectRows(
            .profiles(.profileBindings),
            clean,
            edited
        )

        edited = clean
        edited.spaces = [SpaceID("new")]
        expectRows(.spaces(.spaceList), clean, edited)

        edited = clean
        edited.lineups = [Lineup(name: "Work", count: 1, cells: [:])!]
        expectRows(.spaces(.lineups), clean, edited)

        edited = clean
        edited.ignoreRules = ["com.apple.finder"]
        expectRows(.appRules(.ignoreRules), clean, edited)

        edited = clean
        edited.layers[0].bindings = [
            KeyBinding(
                combo: "alt-j",
                lua: "KiwiDesk.focus(\"down\")"
            )
        ]
        expectRows(.shortcuts(.layers), clean, edited)

        edited = clean
        edited.layers[0].icon = "star"
        expectRows(.shortcuts(.layersIcon), clean, edited)

        edited = clean
        var stackOvr = StackOverride()
        stackOvr.masterRatio = 0.5
        edited.settings.stack.override[SpaceID("a")] = stackOvr
        expectRows(
            .layout(.stackOverrideMasterRatio),
            clean,
            edited
        )

        edited = clean
        var scrollOvr = ScrollingOverride()
        scrollOvr.slotSize = .points(400)
        edited.settings.scrolling.override[SpaceID("a")] =
            scrollOvr
        expectRows(
            .layout(.scrollingOverrideSlotSize),
            clean,
            edited
        )

        var pinBase = clean
        pinBase.spaces = [SpaceID("a")]
        edited = pinBase
        edited.spacePins[SpaceID("a")] = ScreenSlotKey(count: 1, number: 1)
        expectRows(.screens(.spacePins), pinBase, edited)

        // Rename pairs positionally (same count, in-place map
        // — `spacesRenameRows`' zip), so the mutation keeps
        // the count and changes one name.
        var renameBase = clean
        renameBase.spaces = [SpaceID("a")]
        edited = renameBase
        edited.spaces = [SpaceID("b")]
        expectRows(.spaces(.spacesName), renameBase, edited)
    }

    @Test("a value pair narrates both sides")
    func valuePairNarrates() {
        pinEnglish()
        let clean = GuiConfig()
        var edited = clean
        edited.settings.gapsGlobal.outer.top = 24
        let rows = SettingsValueReadout.rows(
            for: .gaps(.outerTop),
            old: clean,
            new: edited
        )
        #expect(rows.count == 1)
        #expect(rows.first?.oldValue == "10 pt")
        #expect(rows.first?.newValue == "24 pt")
    }

    @Test("a master row reads mixed when its edges disagree")
    func masterReadsMixed() {
        pinEnglish()
        let clean = GuiConfig()
        var edited = clean
        edited.settings.gapsGlobal.outer.top = 24
        let rows = SettingsValueReadout.rows(
            for: .gaps(.outer),
            old: clean,
            new: edited
        )
        #expect(rows.first?.oldValue == "10 pt")
        #expect(rows.first?.newValue == "mixed")
    }

    @Test("a toggle narrates state words, never true/false")
    func togglesNarrateWords() {
        pinEnglish()
        let clean = GuiConfig()
        for key in modelPathKeys where !instanced(key) {
            for row in SettingsValueReadout.rows(
                for: key,
                old: clean,
                new: clean
            ) {
                for value in [row.oldValue, row.newValue] {
                    #expect(
                        value != "true" && value != "false",
                        Comment(
                            rawValue:
                                "\(key.id) leaks a raw Bool"
                        )
                    )
                }
            }
        }
    }

    /// Every changed setting the attribution books yields at
    /// least one row through the row source — the panel-level
    /// promise: count and list cover the same draft. Proven on
    /// a broad mutation rather than key-by-key, so a key whose
    /// narration filters ITS OWN change to nothing reds here.
    @Test("booked changes always render rows")
    func bookedChangesRenderRows() {
        pinEnglish()
        let clean = GuiConfig()
        var edited = clean
        edited.settings.gapsGlobal.inner.horizontal = 4
        edited.settings.minWindowSizes = MinWindowSizes(all: 350)
        edited.settings.borderStyle.enabled.toggle()
        edited.settings.kiwishelf.thickness += 4
        edited.spaces = [SpaceID("a"), SpaceID("b")]
        edited.settings.animations.onScrolling.toggle()
        let diff = SettingsDraftDiff.between(
            config: edited,
            cleanConfig: clean
        )
        #expect(diff.unattributed.isEmpty)
        for key in diff.changedSettings {
            let rows = SettingsValueReadout.rows(
                for: key,
                old: clean,
                new: edited
            )
            #expect(
                !rows.isEmpty,
                Comment(
                    rawValue:
                        "\(key.id) was booked but narrates "
                        + "nothing"
                )
            )
        }
    }

    private func expectRows(
        _ key: SettingKey,
        _ old: GuiConfig,
        _ new: GuiConfig,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let rows = SettingsValueReadout.rows(
            for: key,
            old: old,
            new: new
        )
        #expect(
            !rows.isEmpty,
            Comment(
                rawValue: "\(key.id) narrates no rows"
            ),
            sourceLocation: sourceLocation
        )
    }
}
