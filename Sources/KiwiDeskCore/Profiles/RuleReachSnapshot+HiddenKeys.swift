import Foundation

/// A profile's page less the second chords its rows cannot draw
/// (#4302).
public struct HiddenKeyDrop: Equatable, Sendable {
    public var layers: [KeyLayer]
    public var dropped: [NavigationChords.Dropped] = []
    /// Keys whose shared row went, a Space verb keeping its own digit:
    /// this profile leaves them out.
    public var leftOut: [String] = []
}

extension RuleReachSnapshot {
    /// `page` with one chord per navigation action where the profile
    /// holds an own row beside the shared one: both work and a row
    /// draws one (#1797). Two shared rows are not this profile's to
    /// settle, and a shared chord the draft moved waits for the next
    /// Save.
    public func droppingHiddenKeys(
        _ page: [KeyLayer],
        of profile: String,
        opened: [UUID: KeyBinding],
        liveSpaces: Set<SpaceID>
    ) -> HiddenKeyDrop {
        typealias Table = RuleReachTable<String>
        let storedPage = Table.allCombos(storedKeyLayers(for: profile))
        let storedBase = Table.allCombos(storedKeyBase)
        let paged = Table.pageRows(
            page,
            opened: opened,
            storedPage: storedPage,
            storedBase: storedBase
        )
        var result = HiddenKeyDrop(layers: page)
        for at in page.indices {
            let name = page[at].name
            func key(_ row: KeyBinding) -> String {
                Table.key(of: row, layer: name) ?? ""
            }
            func isShared(_ row: KeyBinding) -> Bool {
                KeyRowSplit(
                    page: paged[key(row)] ?? [],
                    storedPage: storedPage[key(row)] ?? [],
                    storedBase: storedBase[key(row)] ?? []
                ).shared.contains(row.combo)
            }
            let rows = page[at].pressBindings.filter { !$0.combo.isEmpty }
            let pairs = NavigationChords.deduplicated(
                rows.filter(isShared) + rows.filter { !isShared($0) },
                liveSpaces: liveSpaces
            ).dropped
            for pair in pairs {
                if isShared(pair.dropped) {
                    guard !isShared(pair.kept),
                        storedBase[key(pair.dropped)]?
                            .contains(pair.dropped.combo) == true
                    else { continue }
                    result.leftOut.append(key(pair.dropped))
                }
                result.layers[at].bindings.removeAll {
                    $0.id == pair.dropped.id
                }
                result.dropped.append(pair)
            }
        }
        return result
    }
}
