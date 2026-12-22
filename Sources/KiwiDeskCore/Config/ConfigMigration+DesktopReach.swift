import Foundation

/// Turns a stored `sticky.desktop_reach: true` off (#4233, owner
/// ruling 2026-12-22): the group encodes whole, so a stored true is
/// almost always the old default rather than a choice, and no stored
/// signal tells the two apart; whoever chose it sets it once more.
/// Reaches a profile's `settings` and a bundle's inline profiles
/// (`DesktopReachMigrationTests`). An absent key meant on and now
/// reads off, which is the same ruling, so the step writes none.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history: at or above them a true is the user's.
    static let desktopReachProfileFormat = 53
    static let desktopReachBundleFormat = 66
    private static let desktopReachGroupKey = "sticky"
    private static let desktopReachKey = "desktop_reach"

    @Sendable
    static func migratingDesktopReachOff(_ data: Data) -> Data? {
        guard
            stampBelow(
                data,
                file: desktopReachProfileFormat,
                bundle: desktopReachBundleFormat
            )
        else { return nil }
        return surgicallyApplying(
            data,
            gate: {
                $0.range(of: Data("\"\(desktopReachKey)\"".utf8)) != nil
            },
            rewriting: withDesktopReachOff,
            editing: desktopReachTextOff
        )
    }

    /// The two paths: the root's own `settings`, and each inline
    /// profile's under `profiles`.
    private static func withDesktopReachOff(_ node: Any) -> (Any, Bool) {
        guard var root = node as? [String: Any] else { return (node, false) }
        if let profiles = root[glassProfilesKey] as? [[String: Any]] {
            let out = profiles.map { desktopReachOff(in: $0) ?? $0 }
            guard profiles.contains(where: { desktopReachOff(in: $0) != nil })
            else { return (node, false) }
            root[glassProfilesKey] = out
            return (root, true)
        }
        guard let out = desktopReachOff(in: root) else { return (node, false) }
        return (out, true)
    }

    /// `profile` with its reach off, nil where it is not on.
    private static func desktopReachOff(
        in profile: [String: Any]
    ) -> [String: Any]? {
        guard var settings = profile[glassSettingsKey] as? [String: Any],
            var sticky = settings[desktopReachGroupKey] as? [String: Any],
            sticky[desktopReachKey] as? Bool == true
        else { return nil }
        sticky[desktopReachKey] = false
        settings[desktopReachGroupKey] = sticky
        var out = profile
        out[glassSettingsKey] = settings
        return out
    }

    /// Every `true` literal of the key where it stands; the envelope
    /// refuses an edit that differs from the walk.
    static func desktopReachTextOff(_ text: String) -> Data? {
        let hits = JSONKeyLexer.entries(in: text).filter {
            $0.key == desktopReachKey && $0.value == "true"
        }
        guard !hits.isEmpty else { return nil }
        var out = Array(text.utf8)
        // Back to front, so an earlier range stays valid.
        for hit in hits.reversed() {
            out.replaceSubrange(hit.valueRange, with: Array("false".utf8))
        }
        return Data(out)
    }
}
