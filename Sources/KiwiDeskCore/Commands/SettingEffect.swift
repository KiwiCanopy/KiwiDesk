import Foundation

/// What a stored setting does where it is not what its name says
/// (#3066): no effect at all, or another value's. Judged as
/// Settings judges it, on any screen and in any layout. Core names
/// the reason; Settings and the CLI narrate it (#96).
public struct SettingEffect: Codable, Sendable, Equatable {
    /// Why the stored value does not take effect as named. Only a
    /// reason that follows from the stored settings — never a
    /// Settings-session or a Mac fact (#3066 ruling 3).
    public enum Reason: String, Codable, Sendable, CaseIterable {
        /// An Auto bar shares its edge with a bar set to Always,
        /// which keeps it shown (#761).
        case besideAlwaysBar = "beside_always_bar"
        /// An Auto Pocket sits on the edge of a bar shown at rest,
        /// which keeps it shown as a section of that bar (#2978).
        case barOnPocketEdge = "bar_on_pocket_edge"
        /// A Boxed shelf draws no plate, so Grow plays as Unfold
        /// (#2556).
        case noPlate = "no_plate"
        /// No bar ever hides, so nothing reveals (owner ruling,
        /// 2026-10-21).
        case noBarHides = "no_bar_hides"
    }

    public var reason: Reason
    /// The value the stored one plays as; nil where it has no
    /// effect at all.
    public var playsAs: JSONValue?

    public init(_ reason: Reason, playsAs: JSONValue? = nil) {
        self.reason = reason
        self.playsAs = playsAs
    }

    enum CodingKeys: String, CodingKey {
        case reason
        case playsAs = "plays_as"
    }
}

/// A settings leaf a setter note covers — the ruled first set, the
/// Show and reveal family (#3066 ruling 3) — each with the keep
/// pointer a change report names it by.
public enum EffectLeaf: Hashable, Sendable, CaseIterable {
    case spaceBarVisibility
    /// The App Bar's own visibility in a layout that hosts one.
    case appBarVisibility(LayoutMode)
    case pocketVisibility
    case revealStyle

    public static var allCases: [EffectLeaf] {
        [.spaceBarVisibility]
            + LayoutMode.allCases.filter {
                TilingSettings.appBarPath(for: $0) != nil
            }.map(EffectLeaf.appBarVisibility)
            + [.pocketVisibility, .revealStyle]
    }

    /// The leaf's keep pointer path, `settings` first — read off the
    /// encoder by writing two values and diffing, so a renamed key
    /// moves it.
    public var path: [String] { Self.paths[self] ?? [] }

    /// The covered leaf at a keep pointer path, if any.
    public static func at(_ path: [String]) -> EffectLeaf? {
        leaves[path]
    }

    private static let paths: [EffectLeaf: [String]] = Dictionary(
        uniqueKeysWithValues: allCases.map { ($0, $0.probedPath) }
    )

    private static let leaves: [[String]: EffectLeaf] = Dictionary(
        paths.map { ($0.value, $0.key) },
        uniquingKeysWith: { first, _ in first }
    )

    private var probedPath: [String] {
        var a = TilingSettings()
        var b = TilingSettings()
        write(0, into: &a)
        write(1, into: &b)
        let leaf = KeepPointer.diff(a.keepJSON, b.keepJSON).first ?? []
        return [KeepRoot.settings] + leaf
    }

    /// Writes one of two distinct values, through the setter Settings
    /// and the verb share.
    private func write(_ pick: Int, into settings: inout TilingSettings) {
        let shown: ShelfVisibility = pick == 0 ? .always : .hidden
        switch self {
        case .spaceBarVisibility:
            settings.spaceBarStyle.setVisibility(shown)
        case .appBarVisibility(let mode):
            settings.setAppBarVisibility(shown, in: mode)
        case .pocketVisibility:
            settings.kiwishelf.pocketVisibility = shown
        case .revealStyle:
            settings.kiwishelf.revealStyle = pick == 0 ? .slide : .fade
        }
    }
}

extension TilingSettings {
    /// The effect at a keep pointer path, nil where the leaf is not
    /// covered or takes effect as named.
    public func effect(at path: [String]) -> SettingEffect? {
        EffectLeaf.at(path).flatMap(effect(of:))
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
            return besideAlways(.space, in: LayoutMode.allCases)
        case .appBarVisibility(let mode):
            guard appBarVisibility(in: mode) == .auto else { return nil }
            return besideAlways(.app, in: [mode])
        case .pocketVisibility:
            guard kiwishelf.pocketVisibility == .auto else { return nil }
            let kept = screenVariants.contains { screen in
                LayoutMode.allCases.contains {
                    screen.barKeepsAutoPocket(in: $0, on: nil)
                }
            }
            return kept
                ? SettingEffect(
                    .barOnPocketEdge,
                    playsAs: .string(ShelfVisibility.always.rawValue)
                ) : nil
        case .revealStyle:
            if !someBarHides { return SettingEffect(.noBarHides) }
            let played = kiwishelf.playedRevealStyle
            return played == kiwishelf.revealStyle
                ? nil
                : SettingEffect(.noPlate, playsAs: .string(played.rawValue))
        }
    }

    /// An Auto `bar` an Always bar on its edge keeps shown, on some
    /// screen in one of `modes` (#761).
    private func besideAlways(
        _ bar: ShelfBar,
        in modes: [LayoutMode]
    ) -> SettingEffect? {
        let kept = screenVariants.contains { screen in
            modes.contains { screen.autoReadsAlways(bar, in: $0, on: nil) }
        }
        return kept
            ? SettingEffect(
                .besideAlwaysBar,
                playsAs: .string(ShelfVisibility.always.rawValue)
            ) : nil
    }
}
