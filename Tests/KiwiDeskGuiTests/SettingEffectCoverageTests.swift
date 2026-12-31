import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The setter-note census (#3066 ruling 5): every key a gate
/// resolver answers is covered by Core's verdict or registered in
/// `noSetterNote` with its reason, and every Core leaf has a row. It
/// sees gate keys only: a note drawn under a row with no gate is
/// review's (bars-visibility.md). The resolver list is floored by a count of
/// declarations, which a resolver added while another is removed
/// keeps equal; that swap is review's.
@Suite("Setter note census", .tags(.census))
struct SettingEffectCoverageTests {
    /// Each gate resolver's answered keys, `resolved` and
    /// `resolvedElsewhere`, which each area's gate suite pins to its
    /// census gates (gui-census.md, the census-gate convergence).
    private static let resolvers: [Set<SettingKey>] = [
        BarsGates.resolved.union(BarsGates.resolvedElsewhere),
        LayoutDefaultsGates.resolved.union(
            LayoutDefaultsGates.resolvedElsewhere
        ),
        ShortcutsGates.resolved.union(ShortcutsGates.resolvedElsewhere),
        LineupsGates.resolved,
        SpacesGates.resolved.union(SpacesGates.resolvedElsewhere),
        GeneralGates.resolved.union(GeneralGates.resolvedElsewhere),
        AppRulesGates.resolved.union(AppRulesGates.resolvedElsewhere),
        ScreensGates.resolved.union(ScreensGates.resolvedElsewhere),
        KiwiVisionGates.resolved,
        ClipboardHistoryGates.resolved,
        DesktopOverviewGates.resolved,
        SpaceOverviewGates.resolved,
        ProfilesGates.resolved.union(ProfilesGates.resolvedElsewhere),
        AnimationsGates.resolved.union(
            AnimationsGates.resolvedElsewhere
        ),
        GapsBordersGates.resolved.union(
            GapsBordersGates.resolvedElsewhere
        ),
    ]

    private var gated: Set<SettingKey> {
        Self.resolvers.reduce(into: []) { $0.formUnion($1) }
    }

    @Test("every resolved key is covered or registered, not both")
    func everyGateIsClassified() {
        let covered = Set(SettingEffectCoverage.covered.keys)
        let register = Set(SettingEffectCoverage.noSetterNote.keys)
        #expect(covered.isDisjoint(with: register))
        for key in gated {
            if !covered.contains(key), !register.contains(key) {
                Issue.record("\(key.id) has no setter-note answer")
            }
        }
        // A stale register entry names no gate any more.
        for key in register.subtracting(gated) {
            Issue.record("\(key.id) is registered but not gated")
        }
    }

    @Test("every Core leaf has a covered row")
    func everyLeafIsRowed() {
        #expect(
            Set(SettingEffectCoverage.covered.values)
                == Set(EffectLeaf.allCases)
        )
    }

    @Test("the resolver list is every resolver in the tree")
    func resolverListIsWhole() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let declaration = try Regex(
            #"static\s+(let|var)\s+resolved\s*:"#
        )
        var declaring = 0
        for url in try SourceScan.censusSources(under: root) {
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            declaring += source.matches(of: declaration).count
        }
        #expect(declaring == Self.resolvers.count)
    }
}
