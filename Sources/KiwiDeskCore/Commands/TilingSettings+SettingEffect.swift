import Foundation

/// The setter verdict (#3066): why a covered leaf's stored value
/// does not take effect as named.
extension TilingSettings {
    /// The effect at a keep pointer path — a leaf's own, or a
    /// screen's or area's own value of it — nil where the leaf is not
    /// covered or takes effect as named.
    public func effect(at path: [String]) -> SettingEffect? {
        if let leaf = EffectLeaf.at(path) { return effect(of: leaf) }
        guard let scoped = EffectLeaf.onScreen(path) else { return nil }
        return effect(of: scoped.leaf, on: scoped.screen)
    }

    /// Why `leaf`'s stored value does not take effect as named on
    /// some screen in some layout — the ONE verdict Settings' notes
    /// and the setter's change report both read (#3066 ruling 4). A
    /// visibility is judged only while its own value is Auto, so a
    /// screen's own Auto never notes another value.
    public func effect(of leaf: EffectLeaf) -> SettingEffect? {
        switch leaf {
        case .spaceBarVisibility:
            guard spaceBarStyle.visibility == .auto else { return nil }
            return besideAlways(.space, LayoutMode.allCases, screenVariants)
        case .appBarVisibility(let mode):
            guard appBarVisibility(in: mode) == .auto else { return nil }
            return besideAlways(.app, [mode], screenVariants)
        case .pocketVisibility:
            guard kiwishelf.pocketVisibility == .auto else { return nil }
            let kept = screenVariants.contains { screen in
                LayoutMode.allCases.contains {
                    screen.barKeepsAutoPocket(in: $0, on: nil)
                }
            }
            return kept ? Self.playsAlways(.barOnPocketEdge) : nil
        case .revealStyle:
            if !someBarHides { return SettingEffect(.noBarHides) }
            // The cause is named, never inferred from the remap.
            guard kiwishelf.revealStyle == .grow, !kiwishelf.drawsPlate
            else { return nil }
            return SettingEffect(
                .noPlate,
                playsAs: .string(kiwishelf.playedRevealStyle.rawValue)
            )
        }
    }

    /// `leaf`'s verdict for the value `screen` (a Screen N key, or an
    /// area's) holds of its own (#3517), in any layout; nil for a
    /// leaf no screen overrides.
    public func effect(
        of leaf: EffectLeaf,
        on screen: String
    ) -> SettingEffect? {
        let shown = onScreen(screen)
        switch leaf {
        case .spaceBarVisibility:
            guard shown.spaceBarStyle.visibility == .auto else {
                return nil
            }
            return besideAlways(.space, LayoutMode.allCases, [shown])
        case .appBarVisibility(let mode):
            guard shown.appBarVisibility(in: mode) == .auto else {
                return nil
            }
            return besideAlways(.app, [mode], [shown])
        case .pocketVisibility, .revealStyle:
            return nil
        }
    }

    /// An Auto `bar` an Always bar on its edge keeps shown, on one of
    /// `screens` in one of `modes` (#761).
    private func besideAlways(
        _ bar: ShelfBar,
        _ modes: [LayoutMode],
        _ screens: [TilingSettings]
    ) -> SettingEffect? {
        let kept = screens.contains { screen in
            modes.contains { screen.autoReadsAlways(bar, in: $0, on: nil) }
        }
        return kept ? Self.playsAlways(.besideAlwaysBar) : nil
    }

    private static func playsAlways(
        _ reason: SettingEffect.Reason
    ) -> SettingEffect {
        SettingEffect(
            reason,
            playsAs: .string(ShelfVisibility.always.rawValue)
        )
    }
}
