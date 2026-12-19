import Foundation

/// Three looks' bars fit their own wallpapers, and Clean Light's
/// focused-window colour reads on its bar (#4090, owner 2026-12-20):
/// settings, a shared look, a saved look and an exported look file
/// wearing one unchanged take the new values
/// (`LookColorsMigrationTests`). One step, as every match reads the
/// values as they were: KiwiOS 09 wears Clean Light too. It runs
/// after `migratingSolidTaskbar` and `migratingKiwiOS09Border`,
/// whose output it knows. A palette library and a look's credit are
/// left alone, as in `migratingHandleStamp`.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history: above them the old values are the user's.
    static let lookColorsProfileFormat = 52
    static let lookColorsGuiFormat = 32
    static let lookColorsLookFormat = 8
    static let lookColorsBundleFormat = 65

    /// One value the step moves: its look path, the old value as a
    /// pattern of the file's text, and the new one.
    private struct LookEdit {
        let path: String
        let old: String
        let value: Any

        static func hex(_ path: String, _ old: String, _ new: String) -> Self {
            Self(path: path, old: "\"(?i:\(old))\"", value: new)
        }

        var literal: String {
            (value as? String).map { "\"\($0)\"" } ?? "\(value)"
        }
    }

    @Sendable
    static func migratingLookColors(_ data: Data) -> Data? {
        guard belowLookColorsFloor(data) else { return nil }
        var made: [LookEdit] = []
        return surgicallyApplying(
            data,
            rewriting: { node in
                rewritingWornLooks(
                    in: node,
                    settings: { recoloredSettings($0, &made) },
                    look: { recoloredLook($0, worn: true, &made) },
                    saved: { recoloredLook($0, worn: false, &made) }
                )
            },
            editing: { lookColorsText($0, made) }
        )
    }

    /// An exported look file's body, under `look`, ungated: its
    /// `lookExportSteps` entry is the floor.
    @Sendable
    static func migratingLookColorsExport(_ data: Data) -> Data? {
        surgicallyApplying(
            data,
            rewriting: { node in
                var made: [LookEdit] = []
                guard var root = node as? [String: Any],
                    let look = root["look"] as? [String: Any],
                    let out = recoloredLook(look, worn: false, &made)
                else { return (node, false) }
                root["look"] = out
                return (root, true)
            },
            editing: { _ in nil }
        )
    }

    private static func belowLookColorsFloor(_ data: Data) -> Bool {
        guard
            let root = try? JSONSerialization.jsonObject(with: data)
                as? [String: Any]
        else { return false }
        let format = root["format"] as? Int ?? 0
        switch shape(of: root) {
        case .bundle: return format < lookColorsBundleFormat
        case .profile: return format < lookColorsProfileFormat
        case .gui: return format < lookColorsGuiFormat
        case .looks: return format < lookColorsLookFormat
        case .palettes: return false
        }
    }

    /// What moves for the values `read` answers. KiwiOS 09's outline
    /// is `outlined` as #4080 left it: gone where it was worn
    /// uncredited, kept in a saved, exported or credited copy.
    private static func lookEdits(
        outlined: Bool,
        _ read: (String) -> Any?
    ) -> [LookEdit] {
        let fill = solidTaskbarFillPath
        if isTaskbar(fill: solidTaskbarFill, read) {
            return [.hex(fill, solidTaskbarFill, "#000412")]
        }
        if isSakura(read) {
            return [
                .hex(fill, "#2C2C2EB3", "#2A1A2CB3"),
                LookEdit(
                    path: "kiwishelf.fill_fade",
                    old: "50(?:\\.0+)?(?![0-9.])",
                    value: 0
                ),
            ]
        }
        var edits: [LookEdit] = []
        if wearsPalette("Clean Light", read) {
            edits.append(
                .hex("space_bar.focused_item_color", "#FF9F0A", "#C93400")
            )
        }
        if isKiwiOS09(outlined: outlined, read) {
            edits.append(.hex(fill, "#F2F2F7B3", "#F2F2F7"))
        }
        return edits
    }

    /// A `TilingSettings` object, its values read by dotted path.
    private static func recoloredSettings(
        _ settings: [String: Any],
        _ made: inout [LookEdit]
    ) -> [String: Any]? {
        let edits = lookEdits(outlined: settings["look_origin"] != nil) {
            lookValue(at: $0, in: settings)
        }
        guard !edits.isEmpty else { return nil }
        var out = settings
        for edit in edits {
            let parts = edit.path.split(separator: ".").map(String.init)
            guard var group = out[parts[0]] as? [String: Any] else {
                continue
            }
            group[parts[1]] = edit.value
            out[parts[0]] = group
        }
        made += edits
        return out
    }

    /// The shared look's body where `worn`, else a library look: its
    /// flat maps.
    private static func recoloredLook(
        _ look: [String: Any],
        worn: Bool,
        _ made: inout [LookEdit]
    ) -> [String: Any]? {
        guard var style = look["style"] as? [String: Any],
            var colors = look["colors"] as? [String: Any]
        else { return nil }
        let edits = lookEdits(outlined: !worn || look["origin"] != nil) {
            colors[$0] ?? style[$0]
        }
        guard !edits.isEmpty else { return nil }
        for edit in edits {
            if colors[edit.path] != nil {
                colors[edit.path] = edit.value
            } else {
                style[edit.path] = edit.value
            }
        }
        made += edits
        var out = look
        out["style"] = style
        out["colors"] = colors
        return out
    }

    /// Each value the walk moved written over the old one where it
    /// stands; the envelope refuses an edit that reached another
    /// look's.
    private static func lookColorsText(
        _ text: String,
        _ edits: [LookEdit]
    ) -> Data? {
        var out = text
        for edit in edits {
            let parts = edit.path.split(separator: ".")
            out = out.replacingOccurrences(
                of: "(\"(?:\(parts[0])\\.)?\(parts[1])\"\\s*:\\s*)"
                    + edit.old,
                with: "$1\(edit.literal)",
                options: .regularExpression
            )
        }
        return out == text ? nil : Data(out.utf8)
    }
}
