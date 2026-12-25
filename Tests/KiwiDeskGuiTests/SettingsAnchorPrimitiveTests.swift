import Foundation
import Testing

/// The primitive sweeps behind the catalog (#277 part 2): the
/// shapes that must ONLY exist inside the blessed files, so a
/// feature call site cannot re-grow the hand-anchoring
/// conventions the catalog retired. Fail-shut throughout: a new
/// site either moves to the primitive or is allow-listed here
/// with its reason.
///
/// The reveal contract these defend is stated once, at the code
/// (`SettingsReveal.swift`). Each test below says only what it
/// checks and why a source scan is the tool — the type system
/// closes the rest (#573).
@Suite("Settings anchor primitives", .tags(.census))
struct SettingsAnchorPrimitiveTests {
    /// Rooted at the whole GUI target, not `Settings/`: the
    /// modifiers are `internal` `View` extensions, so a call site
    /// in `Shortcuts/` would be just as wrong and was previously
    /// unswept. Zero hits live outside `Settings/` today, so the
    /// wider root is free and closes it permanently.
    private var guiDir: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
    }

    /// `file -> count` for every file containing `needle`.
    private func occurrences(
        of needle: String,
        excluding allowed: Set<String>
    ) throws -> [(name: String, count: Int)] {
        var hits: [(name: String, count: Int)] = []
        for file in try SourceScan.censusSources(under: guiDir)
        where !allowed.contains(file.lastPathComponent) {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            let count = source.occurrences(of: needle)
            if count > 0 {
                hits.append((file.lastPathComponent, count))
            }
        }
        return hits
    }

    private func describe(
        _ hits: [(name: String, count: Int)]
    ) -> String {
        hits.map { "\($0.name) ×\($0.count)" }
            .joined(separator: ", ")
    }

    /// Every drawer renders through `SettingsDisclosure`, which
    /// owns the anchor pairing and the auto-expand. Part 1's six
    /// dead entries were bare `DisclosureGroup`s nobody anchored
    /// — with the wrapper mandatory, the mistake has no home.
    @Test("no bare DisclosureGroup outside the wrapper")
    func bareDisclosuresAreConfined() throws {
        let hits = try occurrences(
            of: "DisclosureGroup(",
            excluding: [
                // The wrapper itself.
                "SettingsDisclosure.swift",
                // The per-Space Overrides… popover's dormant
                // drawer: the popover opens from a row button,
                // not a destination, so no reveal can target
                // its interior — a wrapper would promise an
                // auto-expand that can never fire. Its label
                // also interpolates a live count, which a
                // static catalog cannot carry.
                "SpaceOverrideRows+Footer.swift",
            ]
        )
        #expect(
            hits.isEmpty,
            Comment(
                rawValue:
                    "bare DisclosureGroup(s) outside "
                    + "SettingsDisclosure — wrap them, or "
                    + "allow-list with a reason: "
                    + describe(hits)
            )
        )
    }

    /// Declarations live in the catalog, full stop. An inline
    /// construction at a view would render and anchor a control
    /// the index never enumerates — findable never, the exact
    /// silent gap the one-list design closes.
    @Test("no descriptor construction outside the catalog")
    func descriptorConstructionIsConfined() throws {
        var catalogFiles: Set<String> = []
        for file in try SourceScan.censusSources(under: guiDir)
        where SourceScan.isCatalogFile(
            file.lastPathComponent
        ) {
            catalogFiles.insert(file.lastPathComponent)
        }
        for needle in ["SettingsControl(", "SettingsDrawer("] {
            let hits = try occurrences(
                of: needle,
                excluding: catalogFiles
            )
            #expect(
                hits.isEmpty,
                Comment(
                    rawValue:
                        "\(needle)…) constructed outside the "
                        + "catalog — declare it in "
                        + "SettingsCatalog: " + describe(hits)
                )
            )
        }
    }

    /// The files that may split the pair across chrome. Sealing
    /// the raw `String` halves closed the literal-id door but not
    /// this one: the typed container halves are `internal`, so
    /// `.searchAnchorCard(someControl)` compiles at any view in
    /// the target, where it anchors WITHOUT washing and mounts a
    /// second copy of an id the real section already owns —
    /// `scrollTo` then has two candidates. More plausible than
    /// the `.id()` door, too, since both surface on autocomplete
    /// for every `View` and read as an instruction.
    private let pairingPrimitives: Set<String> = [
        "SettingsReveal.swift",
        "SettingsSection.swift",
        "SettingsDisclosure.swift",
        // #1741: the collapsible section card is a container
        // shape, the section's plate beside the drawer's reveal.
        "SettingsCollapsibleSection.swift",
        // #4152: the behaviour card is the section's sibling, and
        // the hoisted markers' mount is shared by both.
        "BehaviourCard.swift",
        "SettingsCardAnchoring.swift",
    ]

    @Test("the split halves stay inside the container shapes")
    func containerHalvesAreConfined() throws {
        for needle in [
            ".searchAnchorCard(", ".searchFlashHeader(",
            // The hoisted scroll half (#610): a bare scroll anchor
            // with its wash on the drawer label a level down. Just
            // as much a scroll-without-a-local-wash at a rogue call
            // site as the card half, so it earns the same seal.
            ".searchScrollAnchor(",
        ] {
            let hits = try occurrences(
                of: needle,
                excluding: pairingPrimitives
            )
            #expect(
                hits.isEmpty,
                Comment(
                    rawValue:
                        "\(needle)…) applied outside the "
                        + "container shapes — a control that is "
                        + "its own scroll target takes "
                        + ".searchAnchored(control) whole: "
                        + describe(hits)
                )
            )
        }
    }

    /// The wash-only echo (#3301) lights a control without
    /// scrolling to it, so it is a reveal shape like the split
    /// halves and earns their confinement: `allowed` is the one copy
    /// of who may, each entry with its count and reason.
    private let echoSites: [String: Int] = [
        // The Trackpad card's bindings echo the Mouse card's.
        "GestureListCard.swift": 1
    ]

    @Test("the wash-only echo stays at its ruled sites")
    func echoIsConfined() throws {
        let hits = try occurrences(
            of: ".searchFlashEcho(",
            excluding: ["SettingsReveal.swift"]
        )
        let found = Dictionary(
            uniqueKeysWithValues: hits.map { ($0.name, $0.count) }
        )
        #expect(
            found == echoSites,
            Comment(
                rawValue:
                    ".searchFlashEcho(…) applied at "
                    + describe(hits) + " — rule a new site into "
                    + "echoSites with its reason"
            )
        )
    }

    /// The whole-pair primitive must stay reached-for: at zero
    /// call sites the next self-anchoring control has nothing to
    /// copy and reaches for `.id()` instead. Counts SITES, not
    /// files — two controls that later share a file must not read
    /// as a regression, and a 3→2 drop inside one file must not
    /// hide.
    @Test("self-anchoring controls reach for the primitive")
    func thePrimitiveStaysReachedFor() throws {
        let hits = try occurrences(
            of: ".searchAnchored(",
            excluding: ["SettingsReveal.swift"]
        )
        let sites = hits.reduce(0) { $0 + $1.count }
        #expect(
            sites >= 2,
            Comment(
                rawValue:
                    "searchAnchored is applied at \(sites) "
                    + "site(s); expected at least the two "
                    + "self-anchoring controls (GapRow, the "
                    + "Show-it-in toggles): " + describe(hits)
            )
        )
    }

    /// The hoisted-reveal door (#610) is a new reveal shape, so it
    /// earns the same confinement every other one carries. Confining
    /// the KEY NAME to its three blessed files — declared in
    /// `SettingsReveal`, published from `SettingsDisclosure`,
    /// collected in `SettingsSection` — closes the whole door at
    /// once: a feature file that cannot name `HoistedRevealAnchorsKey`
    /// can neither publish a spurious marker nor read one. That
    /// bubbling-`.preference` mistake is invisible to
    /// `containerHalvesAreConfined`, since the marker's own mount is
    /// legitimately in the section shape. Naming the key, not each
    /// modifier, keeps this robust to how the calls wrap.
    /// `SettingsSection(landsOnItem:)` publishes it too: its card
    /// hands the anchor to the page item around it (#4152).
    private let hoistKeyFiles: Set<String> = [
        "SettingsSection.swift",
        "SettingsReveal.swift",
        "SettingsDisclosure.swift",
        "SettingsCardAnchoring.swift",
    ]

    @Test("the hoisted-reveal key stays inside its shapes")
    func hoistedRevealKeyIsConfined() throws {
        let hits = try occurrences(
            of: "HoistedRevealAnchorsKey",
            excluding: hoistKeyFiles
        )
        #expect(
            hits.isEmpty,
            Comment(
                rawValue:
                    "HoistedRevealAnchorsKey named outside its "
                    + "three shapes (declare/publish/collect) — a "
                    + "feature site naming it can mount or read a "
                    + "spurious hoisted marker: " + describe(hits)
            )
        )
    }

    /// Each card shape mounts the hoisted markers once, or a hit on
    /// a `scrollHoisted` drawer inside it has no scroll target.
    @Test("card shapes mount the hoisted markers")
    func cardShapesMountTheHoist() throws {
        for path in [
            "Components/Common/SettingsSection.swift",
            "Components/Common/BehaviourCard.swift",
        ] {
            let source = try SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent("Sources/KiwiDesk/Settings/")
                    .appendingPathComponent(path)
            )
            let hits =
                source.components(
                    separatedBy: ".hoistsNestedRevealAnchors()"
                ).count - 1
            #expect(hits == 1, Comment(rawValue: path))
        }
    }

    /// #610 must stay reached-for, the same floor
    /// `thePrimitiveStaysReachedFor` holds for `searchAnchored`.
    /// The id-pairing guard the old count check also did is now
    /// sealed by construction (marker id == the drawer's own
    /// published control), but its non-vacuity half is not — drop
    /// `scrollHoisted: true` from a call site and that drawer
    /// silently disembodies its heading again with a green suite.
    /// Five: Gaps ×2, the two bar colour drawers, App Bar overrides.
    @Test("hoisted drawers stay reached-for")
    func hoistedDrawersStayReachedFor() throws {
        let hits = try occurrences(
            of: "scrollHoisted: true",
            excluding: []
        )
        let sites = hits.reduce(0) { $0 + $1.count }
        #expect(
            sites >= 5,
            Comment(
                rawValue:
                    "scrollHoisted: true at \(sites) site(s); "
                    + "expected at least the five shipped hoists "
                    + "(Gaps per-edge/per-axis, App/Space bar "
                    + "colours, App Bar overrides): " + describe(hits)
            )
        )
    }

    /// A section landing on its page item gives up its own anchor, so
    /// a hit on it scrolls nowhere unless an ancestor collects it: each
    /// adopter is named with the file that does.
    private let landsOnItem = [
        "LayoutCard.swift": "LayoutDefaultsSection.swift"
    ]

    @Test("a card landing on its page item has one that collects it")
    func itemLandingsAreCollected() throws {
        let cards = try occurrences(of: "landsOnItem: true", excluding: [])
        #expect(Set(cards.map(\.name)) == Set(landsOnItem.keys))
        let hoists = Set(
            try occurrences(
                of: ".hoistsNestedRevealAnchors()",
                excluding: []
            ).map(\.name)
        )
        #expect(hoists.isSuperset(of: landsOnItem.values))
    }
}
