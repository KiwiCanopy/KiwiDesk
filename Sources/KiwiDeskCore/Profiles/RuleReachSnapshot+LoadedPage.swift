import Foundation

/// The loaded profile's shortcut page as the draft holds it.
public struct LoadedKeyPage: Equatable, Sendable {
    public let profile: String
    public let layers: [KeyLayer]

    public init(profile: String, layers: [KeyLayer]) {
        self.profile = profile
        self.layers = layers
    }
}

/// The loaded profile's own shortcut write (#4302): the page against
/// the shared rows the save leaves, as a stored page's own Save takes
/// it (`overwriteProfile`).
extension RuleReachSnapshot {
    /// `name`'s shortcut override as the save writes it.
    func keyOverride(for name: String) -> KeyLayerOverride? {
        if let page = loadedPage, page.profile == name {
            return KeyLayerOverride.diff(base: keyBase, edited: page.layers)
        }
        return keyLayers.keyLayerOverride(
            for: name,
            original: storedKeyOverrides[name],
            newBase: keyBase,
            templates: keyTemplates
        )
    }

    /// Whether the loaded page's rows are no longer what its file
    /// resolves over the shared rows the save leaves.
    public var loadedPageMoved: Bool {
        guard let page = loadedPage else { return false }
        let base = keyBase
        let file =
            fileKeyCopies[page.profile] ?? fileKeyOverrides[page.profile]
        let old = file.flatMap {
            KeyLayerOverride.diff(base: base, edited: $0.resolved(onto: base))
        }
        let new = KeyLayerOverride.diff(base: base, edited: page.layers)
        guard let old, let new else { return old != new }
        return old.removed != new.removed || old.leftOut != new.leftOut
            || !old.layers.elementsEqual(new.layers, by: Self.sameRows)
    }
}
