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

    /// The map a screen's or area's own value of this leaf is kept
    /// in (#3517), nil for a leaf no screen overrides: a write
    /// scoped to screen `k` touches this path plus `k`.
    public var screenPath: [String]? { Self.screenPaths[self] }

    /// The covered leaf at a keep pointer path, if any.
    public static func at(_ path: [String]) -> EffectLeaf? {
        leaves[path]
    }

    /// The covered leaf and the screen a screen-scoped pointer
    /// names, if any.
    public static func onScreen(
        _ path: [String]
    ) -> (leaf: EffectLeaf, screen: String)? {
        guard let screen = path.last,
            let leaf = screenLeaves[Array(path.dropLast())]
        else { return nil }
        return (leaf, screen)
    }

    /// Every leaf the probe's two writes differ in — one, for a
    /// setter that writes its leaf alone (`SettingEffectTests`).
    static func probe(_ leaf: EffectLeaf, on screen: String?) -> [[String]] {
        var a = TilingSettings()
        var b = TilingSettings()
        leaf.write(.always, .slide, into: &a, on: screen)
        leaf.write(.hidden, .fade, into: &b, on: screen)
        return KeepPointer.diff(a.keepJSON, b.keepJSON)
    }

    static let probeScreen = "1"

    private static let paths: [EffectLeaf: [String]] = Dictionary(
        uniqueKeysWithValues: allCases.map {
            ($0, [KeepRoot.settings] + (probe($0, on: nil).first ?? []))
        }
    )

    private static let screenPaths: [EffectLeaf: [String]] = Dictionary(
        uniqueKeysWithValues: allCases.compactMap { leaf in
            guard leaf.screenScoped,
                let full = probe(leaf, on: probeScreen).first
            else { return nil }
            return (leaf, [KeepRoot.settings] + full.dropLast())
        }
    )

    private static let leaves: [[String]: EffectLeaf] = Dictionary(
        paths.map { ($0.value, $0.key) },
        uniquingKeysWith: { first, _ in first }
    )

    private static let screenLeaves: [[String]: EffectLeaf] = Dictionary(
        screenPaths.map { ($0.value, $0.key) },
        uniquingKeysWith: { first, _ in first }
    )

    /// Whether a screen or area holds a value of its own.
    private var screenScoped: Bool {
        switch self {
        case .spaceBarVisibility, .appBarVisibility: return true
        case .pocketVisibility, .revealStyle: return false
        }
    }

    /// Writes a value through the setter Settings and the verb
    /// share, on `screen` where one is named.
    private func write(
        _ shown: ShelfVisibility,
        _ style: KiwiShelf.RevealStyle,
        into settings: inout TilingSettings,
        on screen: String?
    ) {
        switch (self, screen) {
        case (.spaceBarVisibility, nil):
            settings.spaceBarStyle.setVisibility(shown)
        case (.spaceBarVisibility, let screen?):
            settings.spaceBarStyle.setVisibility(shown, on: screen)
        case (.appBarVisibility(let mode), nil):
            settings.setAppBarVisibility(shown, in: mode)
        case (.appBarVisibility(let mode), let screen?):
            guard let path = TilingSettings.appBarPath(for: mode)
            else { return }
            settings[keyPath: path].setVisibility(shown, on: screen)
        case (.pocketVisibility, _):
            settings.kiwishelf.pocketVisibility = shown
        case (.revealStyle, _):
            settings.kiwishelf.revealStyle = style
        }
    }
}
