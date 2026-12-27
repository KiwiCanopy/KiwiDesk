import Foundation

/// Retires `resize.feedback` (#1255, `ConfigMigrationRoutingTests`,
/// `RefusalSoundMigrationTests`).
///
/// This step changes no VALUE: `ResizeKeys` declares no `feedback`,
/// so a stored one is ignored with or without this run. It only
/// ends the file in the new shape. The value is not carried to
/// `refusal.sound`: `docs/design-decisions.md` ▸ *A refusal DRAWS*
/// (#1255) holds the argument.
extension ConfigMigration {
    /// The retired key, spelled here rather than derived: a
    /// historical step must keep naming what it was written to
    /// name, so a LATER rename composes on top of it instead of
    /// skipping this crossing (the `scroll_speed` precedent).
    static let retiredResizeFeedbackKey = "feedback"

    @Sendable
    static func migratingRetiredResizeFeedback(
        _ data: Data
    ) -> Data? {
        let needle = Data(
            "\"\(retiredResizeFeedbackKey)\"".utf8
        )
        return surgicallyApplying(
            data,
            gate: { $0.range(of: needle) != nil },
            rewriting: withoutResizeFeedback,
            editing: surgicallyDropped
        )
    }

    /// Surgically deletes the entry from raw JSON text, so a
    /// user's file keeps its own formatting and its Doubles keep
    /// their precision (the envelope's docstring carries the
    /// measurement). Stands down unless the retired spelling
    /// occurs exactly once: a textual delete cannot see which
    /// parent it is under, and the tree walk — which can — is
    /// the fallback: a stand-down costs the user's formatting,
    /// never the migration (`ConfigMigrationRoutingTests`).
    static func surgicallyDropped(_ text: String) -> Data? {
        let key = "\"\(retiredResizeFeedbackKey)\""
        guard text.components(separatedBy: key).count == 2
        else { return nil }
        let entry = key + "\\s*:\\s*(true|false)"
        for pattern in [
            entry + "\\s*,\\s*", "\\s*,\\s*" + entry, entry,
        ] {
            let out = text.replacingOccurrences(
                of: pattern,
                with: "",
                options: .regularExpression
            )
            if out != text { return out.data(using: .utf8) }
        }
        return nil
    }

    /// Tree walker dropping the retired key under a `resize`
    /// object. Scoped to that parent rather than by name at any
    /// depth: `feedback` is a common enough word that a future
    /// config gaining one elsewhere would be silently eaten by a
    /// depth-agnostic drop.
    static func withoutResizeFeedback(
        _ node: Any
    ) -> (Any, Bool) {
        if let dict = node as? [String: Any] {
            var out: [String: Any] = [:]
            var changed = false
            for (key, value) in dict {
                let (child, childChanged) =
                    withoutResizeFeedback(value)
                if key == "resize",
                    var resize = child as? [String: Any],
                    resize[retiredResizeFeedbackKey] != nil
                {
                    resize[retiredResizeFeedbackKey] = nil
                    out[key] = resize
                    changed = true
                    continue
                }
                out[key] = child
                changed = changed || childChanged
            }
            return (out, changed)
        }
        if let array = node as? [Any] {
            var out: [Any] = []
            var changed = false
            for value in array {
                let (child, childChanged) =
                    withoutResizeFeedback(value)
                out.append(child)
                changed = changed || childChanged
            }
            return (out, changed)
        }
        return (node, false)
    }
}
