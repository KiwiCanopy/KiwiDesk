import Foundation

/// A bar whose edge may differ per screen (#1948): the Space
/// Bar's and the App Bar's style, and the pocket's edges
/// (`PocketEdges`, #3376). `edgeOverride` is the sparse
/// `space_bar.edge_override` / `app_bar.edge_override` /
/// `kiwishelf.pocket_edge_override` map, keyed by Screen N — `N`,
/// or an area's `N#id` (#3517 rulings 7, 14; #3647 ▸ lane 3c). A
/// reader keys it only through `KiwiCore.screenSlot(of:)` or
/// `areaKey(of:)`, never a fingerprint. Reads are exact: an entry
/// applies to its own key alone, and a key with no entry uses the
/// bar's `edge`; a verb naming a physical screen writes each of its
/// areas (`KiwiCore.areaKeys(named:)`).
///
/// Write a bar's edge only through the `setEdge` doors below. A
/// verb's or Settings' write of a screen's edge equal to the
/// bar's stores nothing for THAT screen, and collapses the entries
/// wherever every screen draws one edge; a look's leaves the
/// entries exactly as they are, so an entry it leaves equal to the
/// bar's edge stays a pin. Every judgement reads EFFECTIVE edges
/// (`edge(on:)`).
/// `BarEdgeWriteCensusTests` holds the raw writes to their named
/// exemptions.
public protocol ScreenEdged {
    var edge: AppBarEdge { get set }
    var edgeOverride: [String: AppBarEdge] { get set }
}

/// The screen numbers and areas a per-screen edge write judges its
/// collapse over and a forget keeps — made only by
/// `KiwiCore.screenEdgeScope(counts:shares:order:)`, so no
/// write can judge fewer.
public struct ScreenEdgeScope: Sendable, Equatable {
    let screens: Set<String>

    /// Whether `key` — `N`, or an area's `N#id` — is in scope
    /// (#3647 ▸ lane 3c).
    func holds(_ key: String) -> Bool {
        screens.contains(key)
    }
}

extension ScreenEdged {
    /// The edge this bar sits on on `screen`, a screen's or an
    /// area's key: its own, else the bar's. Nil asks for the bar's
    /// own edge.
    public func edge(on screen: String?) -> AppBarEdge {
        screen.flatMap { edgeOverride[$0] } ?? edge
    }

    /// Whether some screen draws an edge other than the bar's —
    /// what makes the Settings Position master show no selection
    /// (`TilingSettings.uniformShelfEdge`). A pin equal to the bar's
    /// edge draws the same edge, so it differs in nothing.
    public var screensDiffer: Bool {
        edgeOverride.contains { $0.value != edge }
    }

    /// The bar on every screen: a screen-less `set_edge`, or a
    /// Settings pick of the bar's edge, which writes every level
    /// below it.
    public mutating func setEdge(_ edge: AppBarEdge) {
        self.edge = edge
        edgeOverride = [:]
    }

    /// One screen's or area's edge (#1948, #3517). The bar's own
    /// edge stores nothing for that key. Once every key of `scope`
    /// and of the entries DRAWS one edge (`edge(on:)`), the entries
    /// collapse into the bar's edge, which moves nothing; a key
    /// drawing another edge keeps them apart.
    public mutating func setEdge(
        _ edge: AppBarEdge,
        on screen: String,
        among scope: ScreenEdgeScope
    ) {
        edgeOverride[screen] = edge == self.edge ? nil : edge
        // The written screen is judged too, entry or none.
        let judged = scope.screens.union(edgeOverride.keys)
            .union([screen])
        let drawn = Set(judged.map { self.edge(on: $0) })
        // With no screen known there is nothing to collapse over.
        guard !scope.screens.isEmpty, !edgeOverride.isEmpty,
            drawn.count == 1,
            let shared = drawn.first
        else { return }
        setEdge(shared)
    }

    /// `screen`'s own edge dropped, so it takes the bar's; every other
    /// entry stays (#4152 ▸ lane 6).
    public mutating func clearEdge(on screen: String) {
        edgeOverride[screen] = nil
    }

    /// A look's write: the bar's edge, the entries left exactly as
    /// they are — a screen's own edge is the strongest, and the
    /// tour's Revert (`KiwiCore.unpainted`) restores the edge
    /// alone, never reaching the entries.
    public mutating func setEdgeKeepingScreens(_ edge: AppBarEdge) {
        self.edge = edge
    }

    /// Drops the entries of screens outside `scope` — a forgotten
    /// setup's leftovers (#3324). No screen in scope moves; an
    /// area's entry is judged by its screen (#3517).
    public mutating func keepScreens(in scope: ScreenEdgeScope) {
        edgeOverride = edgeOverride.filter { scope.holds($0.key) }
    }

    /// A merged-away area's entry moved to the area that absorbed
    /// it (#3517 ruling 22), where that area has none of its own;
    /// otherwise the survivor keeps its edge. No other screen moves.
    public mutating func moveScreen(_ old: String, to new: String) {
        guard let moved = edgeOverride.removeValue(forKey: old) else {
            return
        }
        if edgeOverride[new] == nil { edgeOverride[new] = moved }
    }

    /// A split's minted area given the parent area's entry (#3517),
    /// so the split moves no bar. No other screen moves.
    public mutating func copyScreen(_ parent: String, to minted: String) {
        if let edge = edgeOverride[parent] { edgeOverride[minted] = edge }
    }
}

extension TilingSettings {
    /// Both bars' and the pocket's per-screen edges, and both bars'
    /// per-area visibilities, kept to `scope` (#3324, #3376, #3517).
    public mutating func keepScreenEdges(in scope: ScreenEdgeScope) {
        spaceBarStyle.keepScreens(in: scope)
        appBarStyle.keepScreens(in: scope)
        kiwishelf.pocketEdges.keepScreens(in: scope)
        spaceBarStyle.visibilityOverride =
            spaceBarStyle.visibilityOverride.filter { scope.holds($0.key) }
        eachAppBarVisibilityMap { map in
            map = map.filter { scope.holds($0.key) }
        }
    }
}

extension KeyedEncodingContainer {
    /// Leaves an empty `[String: AppBarEdge]` out of the JSON
    /// (#1948). The scope is the TYPE, module-wide: any encode of
    /// that type through a keyed container resolves here, the
    /// bars' synthesized encode of `edgeOverride` and the shelf's
    /// of `pocketEdgeOverride` (#3376) (`SettingsCodingTests` ▸
    /// `screenEdgesEncodeSparse`). A store of that type that must
    /// encode an empty map needs a type of its own.
    mutating func encode(
        _ value: [String: AppBarEdge],
        forKey key: Key
    ) throws {
        guard !value.isEmpty else { return }
        try encodeIfPresent(Optional(value), forKey: key)
    }
}
