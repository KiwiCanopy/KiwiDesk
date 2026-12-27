import Foundation
import Testing

@testable import KiwiDesk

/// The render-site half of the catalog guards (#277 part 2),
/// direction one: the catalog is the one list, so the drift left
/// to catch is a declaration nobody renders — a dead search entry,
/// the shape part 1 shipped six of. Direction two (every anchor
/// primitive is FED a catalog declaration) is
/// `SettingsCatalogArgumentTests`; structural invariants over the
/// enumeration itself are `SettingsCatalogTests`.
@Suite("Settings catalog render sites", .tags(.census))
struct SettingsCatalogSiteTests {
    private var settingsDir: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
    }

    /// Files that NAME a declaration without drawing it. The
    /// search index and its synonym table key their entries on a
    /// control's id, so a mention there proves the declaration is
    /// REGISTERED, never that anything renders it — and a
    /// registration standing in for a render is this guard going
    /// fail-open: pointing a mount at the wrong drawer left it
    /// green once both files mentioned the orphan (guard-prover,
    /// 2026-09-04, #1125). A file that only registers joins this
    /// list; one that draws must not.
    private let registryOnly: Set<String> = [
        "SettingsSearchIndex.swift",
        "SettingsSearchSynonyms.swift",
    ]

    /// A declaration nobody references is a dead search entry — a
    /// reveal on it scrolls nowhere and flashes nothing. Every
    /// catalog property must be reached through its own container
    /// somewhere under `Settings/` outside the catalog files; a
    /// setting of the same name is no reference (#4315). A reference
    /// inside a view nothing mounts still passes.
    @Test("every catalog declaration is referenced by a view")
    func catalogDeclarationsAreReferenced() throws {
        let containers = Self.containers
        #expect(containers.count == SettingsDestination.allCases.count)
        var reached: [String: Set<String>] = [:]
        for file in try SourceScan.censusSources(under: settingsDir)
        where !SourceScan.isCatalogFile(file.lastPathComponent)
            && !registryOnly.contains(file.lastPathComponent)
        {
            let source = try SourceScan.strippedSource(at: file)
            guard source.contains("SettingsCatalog") else { continue }
            reached.merge(
                SourceScan.catalogReferences(
                    in: source,
                    containers: Set(containers.values)
                )
            ) { $0.union($1) }
        }
        var names = 0
        for destination in SettingsDestination.allCases {
            let container = try #require(containers[destination])
            for name in SettingsCatalog.entries(of: destination)
                .compactMap({ $0.propertyPath.last })
            {
                names += 1
                #expect(
                    reached[container]?.contains(name) == true,
                    Comment(
                        rawValue:
                            "\(container).\(name) is declared in the "
                            + "catalog but referenced by no view — a "
                            + "search hit on it reveals nothing"
                    )
                )
            }
        }
        #expect(names > 200)
    }

    /// Each destination's property on `SettingsCatalog`, by the
    /// declaration struct both hold.
    private static var containers: [SettingsDestination: String] {
        let source =
            (try? SourceScan.strippedSource(
                at: SourceScan.repoRoot(from: #filePath)
                    .appendingPathComponent(
                        "Sources/KiwiDesk/Settings/SettingsCatalog.swift"
                    )
            )) ?? ""
        var byType: [String: String] = [:]
        for match in SourceScan.allMatchGroups(
            in: source,
            pattern: #"static let (\w+) = (\w+)\(\)"#,
            groups: [1, 2]
        ) {
            guard let name = match[1], let type = match[2] else { continue }
            byType[type] = name
        }
        var out: [SettingsDestination: String] = [:]
        for destination in SettingsDestination.allCases {
            let container = SettingsCatalog.container(of: destination)
            out[destination] =
                byType[String(describing: type(of: container))]
        }
        return out
    }

    @Test("a setting or a longer name is no reference")
    func onlyTheContainerCounts() {
        func reached(_ source: String) -> Set<String> {
            SourceScan.catalogReferences(
                in: source,
                containers: ["gapsAndBorders"]
            )["gapsAndBorders"] ?? []
        }
        #expect(
            !reached("$model.config.settings.dragGhost.enabled")
                .contains("dragGhost")
        )
        #expect(
            !reached("SettingsCatalog.gapsAndBorders.dragGhostWide")
                .contains("dragGhost")
        )
        #expect(
            !reached("SettingsCatalog.bars.dragGhost").contains("dragGhost")
        )
        #expect(
            reached("SettingsCatalog.gapsAndBorders\n    .dragGhost.text")
                .contains("dragGhost")
        )
        #expect(
            reached(
                "let c = SettingsCatalog.gapsAndBorders\nrow(c.dragGhost)"
            ).contains("dragGhost")
        )
        #expect(
            !reached("let c = SettingsCatalog.gapsAndBorders\nx.c.dragGhost")
                .contains("dragGhost")
        )
    }

    /// Catalog controls must be **stored** (`let` / stored
    /// `var`), never *computed* (`var x: SettingsControl { … }`).
    /// A computed property is invisible to `Mirror`, so the
    /// enumerator never sees it and `unenumerated(in:)` cannot
    /// either — it would ship rendered-but-unsearchable with every
    /// test green. This is the one enumerator gap reflection
    /// cannot self-check, so a source scan closes it.
    @Test("no catalog control is a computed property")
    func catalogControlsAreStored() throws {
        // Only the declaration files (`SettingsCatalog+*`), NOT
        // `SettingsControl.swift` — its `AnySettingsDrawer`
        // protocol legitimately declares `var control:
        // SettingsControl { get }`, which is a requirement, not a
        // catalog control.
        for file in try SourceScan.censusSources(under: settingsDir)
        where SourceScan.isDeclarationFile(
            file.lastPathComponent
        ) {
            let source = try SourceScan.strippedSource(at: file)
            let hit = source.range(
                of:
                    #"\bvar\s+\w+\s*:\s*Settings(Control|Drawer)"#,
                options: .regularExpression
            )
            #expect(
                hit == nil,
                Comment(
                    rawValue:
                        "\(file.lastPathComponent) declares a "
                        + "computed control — Mirror cannot see it, "
                        + "so it is unsearchable. Use `let`."
                )
            )
        }
    }
    /// Every `*Controls` declaration struct must be registered
    /// in `SettingsCatalog.container(of:)`, or reflection never
    /// reaches it — and an unregistered struct is invisible to
    /// every count guard above, since they all reflect over what
    /// IS registered. Contrived while the catalog was one file;
    /// live now that "add a `SettingsCatalog+*` slice" is the
    /// routine move (#573 architect review).
    @Test("every declaration struct is reachable")
    func declarationStructsAreReachable() throws {
        var declarations: [String] = []
        var corpus = ""
        for file in try SourceScan.censusSources(under: settingsDir)
        where SourceScan.isDeclarationFile(
            file.lastPathComponent
        ) {
            let source = try SourceScan.strippedSource(at: file)
            corpus += source
            declarations += SourceScan.allMatches(
                in: source,
                // Keyed on the naming convention, NOT on
                // `: Sendable` — registration as a `static let`
                // is what forces that conformance, so an
                // unregistered struct (the one shape this hunts)
                // is exactly the shape under no pressure to
                // carry it.
                pattern: #"struct (\w+)\b"#
            )
        }
        // Two legitimate ways to be reached, and reflection walks
        // exactly these: a destination container, registered as a
        // `static let` on `SettingsCatalog`; or a drawer's nested
        // children, mounted as `children:`. `container(of:)` is
        // an exhaustive switch, so the compiler already pins the
        // other direction — only a surplus struct can hide.
        #expect(declarations.count >= 10)
        for name in declarations {
            let registered =
                corpus.occurrences(of: "= \(name)()") > 0
            let nested =
                corpus.occurrences(of: "children: \(name)()") > 0
            #expect(
                registered || nested,
                Comment(
                    rawValue:
                        "\(name) is declared but never "
                        + "registered on SettingsCatalog nor "
                        + "mounted as a drawer's children — "
                        + "reflection never reaches it, so it "
                        + "ships rendered-but-unsearchable with "
                        + "every count guard still green"
                )
            )
        }
    }
}
