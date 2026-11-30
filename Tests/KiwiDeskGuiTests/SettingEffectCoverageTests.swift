import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The setter-note census (#3066 ruling 5): every runtime-gated key
/// is covered by Core's verdict or registered in `noSetterNote` with
/// its reason, and every Core leaf has a row. It sees gate keys only:
/// a note drawn under a row with no gate is review's (bars.md).
@Suite("Setter note census")
struct SettingEffectCoverageTests {
    /// Every key whose census gate reads a runtime condition — the
    /// keys each area's gate suite pins to its resolver's
    /// `resolved` and `resolvedElsewhere` (gui.md, the census-gate
    /// convergence).
    private var gated: Set<SettingKey> {
        Set(
            SettingKey.allCases.filter {
                !($0.placement.gate?.runtimeConditions.isEmpty ?? true)
            }
        )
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
}
