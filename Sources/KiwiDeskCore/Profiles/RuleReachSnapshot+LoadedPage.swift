import Foundation

/// A profile's shortcut page as the draft holds it.
public struct KeyPage: Equatable, Sendable {
    public let profile: String
    public let layers: [KeyLayer]
    /// Whether the profile is the loaded one.
    public let isLoaded: Bool

    public init(profile: String, layers: [KeyLayer], isLoaded: Bool) {
        self.profile = profile
        self.layers = layers
        self.isLoaded = isLoaded
    }
}

/// The loaded profile's own shortcut write (#4302): the page against
/// the shared rows the save leaves, as a stored page's own Save takes
/// it (`overwriteProfile`).
extension RuleReachSnapshot {
    /// The page this save writes a file from; a stored page's own Save
    /// writes its file.
    var loadedPage: KeyPage? { keyPage.flatMap { $0.isLoaded ? $0 : nil } }

    var loadedPageMoved: Bool {
        loadedPage.map { pageMoved || marksMoved($0.profile) } ?? false
    }

    /// Whether the draft's layer edits changed `name`'s override: a
    /// layer now shared leaves a copy in its file that the page, equal
    /// to it, does not show (#4299).
    func keyOverrideRelaid(_ name: String) -> Bool {
        storedKeyOverrides[name] != fileKeyOverrides[name]
    }

    /// Whether the page's rows are no longer what its profile's file
    /// resolves over the shared rows the save leaves: the draft's own
    /// edits change that profile's shortcuts. The rows' order is no
    /// edit: rebuilding the shared rows can change it.
    public var pageMoved: Bool {
        guard let page = keyPage else { return false }
        let base = keyBase
        let file =
            fileKeyCopies[page.profile] ?? fileKeyOverrides[page.profile]
        let old = file.flatMap {
            KeyLayerOverride.diff(base: base, edited: $0.resolved(onto: base))
        }
        let new = KeyLayerOverride.diff(base: base, edited: page.layers)
        guard let old, let new else { return old != new }
        return old.removed != new.removed || old.leftOut != new.leftOut
            || !old.layers.elementsEqual(new.layers, by: Self.sameAnyOrder)
    }

    static func sameAnyOrder(_ a: KeyLayer, _ b: KeyLayer) -> Bool {
        func sorted(_ layer: KeyLayer) -> KeyLayer {
            KeyLayer(
                name: layer.name,
                icon: layer.icon,
                bindings: layer.bindings.sorted {
                    ($0.combo, $0.lua) < ($1.combo, $1.lua)
                }
            )
        }
        return sameRows(sorted(a), sorted(b))
    }
}
