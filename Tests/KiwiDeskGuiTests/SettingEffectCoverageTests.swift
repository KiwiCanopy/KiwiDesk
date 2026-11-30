import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The setter-note census (#3066 ruling 5): every key a gate
/// resolver answers is covered by Core's verdict or registered in
/// `noSetterNote` with its reason, and every Core leaf has a row.
@Suite("Setter note census")
struct SettingEffectCoverageTests {
    /// Every gate resolver's answered keys.
    private static let resolvers: [Set<SettingKey>] = [
        BarsGates.resolved, LayoutDefaultsGates.resolved,
        ShortcutsGates.resolved, SpacesGates.resolved,
        GeneralGates.resolved, AppRulesGates.resolved,
        ScreensGates.resolved, KiwiVisionGates.resolved,
        ProfilesGates.resolved, GapsBordersGates.resolved,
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
            #expect(
                covered.contains(key) || register.contains(key),
                "\(key.id) has no setter-note answer"
            )
        }
        // A stale register entry names no gate any more.
        #expect(register.isSubset(of: gated))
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
        let walker = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: nil
        )
        var declaring = 0
        while let url = walker?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let source = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            if source.contains("static let resolved: Set<SettingKey>") {
                declaring += 1
            }
        }
        #expect(declaring == Self.resolvers.count)
    }
}
