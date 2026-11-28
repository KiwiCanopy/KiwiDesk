import Foundation

/// Strips the stored `"default"` flag from every profile (#3648 ▸
/// per-Mac default ruling): a count's default is this Mac's,
/// `machine.json`'s `default_profile`, and a flag cannot tell an
/// automatic default from a chosen one, so it seeds nothing there.
/// `KiwiCore.seedLastProfiles` reads the flags first, from bytes
/// migrated short of this step (`migratedKeepingDefaultFlags`), and
/// seeds `last_profile` alone. Reaches a profile root and a bundle's
/// `profiles[]`; `gui.json` carries no profile
/// (`DefaultFlagMigrationTests`).
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history.
    static let defaultFlagProfileFormat = 46
    static let defaultFlagBundleFormat = 58
    /// The retired key, spelled as history.
    static let retiredDefaultFlagKey = "default"

    @Sendable
    static func migratingDefaultFlagOut(_ data: Data) -> Data? {
        let needle = Data("\"\(retiredDefaultFlagKey)\"".utf8)
        return surgicallyApplying(
            data,
            gate: { data in
                data.range(of: needle) != nil
                    && stampBelow(
                        data,
                        file: defaultFlagProfileFormat,
                        bundle: defaultFlagBundleFormat
                    )
            },
            rewriting: withoutDefaultFlag,
            editing: defaultFlagTextDropped
        )
    }

    /// The root without the flag where it is a profile, and a
    /// bundle's inline profiles without theirs.
    static func withoutDefaultFlag(_ node: Any) -> (Any, Bool) {
        guard var root = node as? [String: Any] else {
            return (node, false)
        }
        switch shape(of: root) {
        case .profile:
            let had = root.removeValue(forKey: retiredDefaultFlagKey)
            return (root, had != nil)
        case .bundle:
            guard var profiles = root["profiles"] as? [[String: Any]]
            else { return (node, false) }
            var changed = false
            for index in profiles.indices
            where profiles[index]
                .removeValue(forKey: retiredDefaultFlagKey) != nil
            {
                changed = true
            }
            root["profiles"] = profiles
            return (root, changed)
        case .gui, .palettes, .looks:
            return (node, false)
        }
    }

    /// A profile file's text with the root's flag member cut out, in
    /// the file's own layout; a bundle takes the parsed rewrite.
    static func defaultFlagTextDropped(_ text: String) -> Data? {
        guard !text.contains("\"\(SetupBundle.shapeMarker)\""),
            let rootOpen = Array(text.utf8).firstIndex(
                of: UInt8(ascii: "{")
            )
        else { return nil }
        let bytes = Array(text.utf8)
        let cuts = JSONKeyLexer.entries(in: text)
            .filter {
                $0.object == rootOpen && $0.key == retiredDefaultFlagKey
            }
            .map { memberCut($0, in: bytes) }
        guard !cuts.isEmpty else { return nil }
        var out = bytes
        for cut in merged(cuts, in: bytes).reversed() {
            out.removeSubrange(cut)
        }
        return Data(out)
    }
}
