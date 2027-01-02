import Foundation
import Testing

@testable import KiwiDeskCore

/// A look and gaps that follow the border (#4608): it stores the
/// result as the number, reads as applied once saved, and ends the
/// choice where it carries none.
@Suite("Looks and following gaps (#4608)")
@MainActor
struct LookFollowingGapTests {
    /// Stale numbers beneath, as a border edit leaves them.
    private func following(enabled: Bool = true) -> TilingSettings {
        var settings = TilingSettings()
        settings.gapsGlobal = .uniform(33)
        settings.gapsGlobal.border = .init(outer: true, inner: true)
        settings.borderStyle.width = 7
        settings.borderStyle.enabled = enabled
        return settings
    }

    @Test(
        "the look carries the border's room, whatever is switched on",
        arguments: [true, false],
        [true, false]
    )
    func storesTheRoom(enabled: Bool, unfocused: Bool) throws {
        var settings = following(enabled: enabled)
        settings.borderStyle.unfocusedEnabled = unfocused
        let value = try #require(
            LookKeys.extract(from: settings)["gap.global"]
        )
        let stored = try #require(GapSetting.stored(value))
        var expected = GapSetting.uniform(7)
        expected.inner = .init(horizontal: 14, vertical: 14)
        expected.border = .init(outer: true, inner: true)
        #expect(stored == expected)
    }

    @Test(
        "a look just saved reads as applied and credited",
        arguments: [true, false]
    )
    func readsAsApplied(enabled: Bool) {
        let settings = following(enabled: enabled)
        let look = ShelfLook.current(named: "Mine", in: settings)
        #expect(look.isStyleApplied(to: settings))
        #expect(look.keptShare(in: settings) == 1)
    }

    @Test("a look with plain numbers ends the choice")
    func numbersEndIt() {
        let plain = ShelfLook.current(named: "Plain", in: TilingSettings())
        var settings = following()
        #expect(!plain.isStyleApplied(to: settings))
        plain.apply(to: &settings)
        #expect(settings.gapsGlobal == .uniform(10))
    }

    @Test("a look whose gaps follow brings the choice and its number")
    func bringsTheChoice() {
        let look = ShelfLook.current(named: "Mine", in: following())
        var settings = TilingSettings()
        look.apply(to: &settings)
        #expect(settings.gaps(for: nil) == .uniform(7))
        #expect(settings.gapsGlobal.outer.top == 7)
    }

    @Test("taking a pick back returns the numbers that stood beneath")
    func unpickReturnsTheNumbers() {
        let before = following()
        var picked = before
        ShelfLook.current(named: "P", in: TilingSettings())
            .apply(to: &picked)
        #expect(
            ShelfLook.unpicked(picked, to: before).gapsGlobal
                == before.gapsGlobal
        )
        #expect(
            KiwiCore.unpainted(picked, to: before).gapsGlobal
                == before.gapsGlobal
        )
    }

    @Test("a bundled look sets numbers alone")
    func bundledLooksCarryNumbers() {
        for look in LookCatalog.bundled(
            sizes: [CGSize(width: 1512, height: 982)]
        ) {
            let gaps = look.style["gap.global"].flatMap(GapSetting.stored)
            #expect(gaps?.border == .init(), "\(look.name)")
        }
    }
}
