import Foundation

@testable import KiwiDeskCore

/// The arguments `KeepSetterSweepTests` runs each setting command
/// with. Most are read off the command's record; a row here is one the
/// record cannot shape.
enum KeepSetterSamples {
    struct Call {
        let verb: String
        let args: [JSONValue]
        init(_ verb: String, _ args: [JSONValue]) {
            self.verb = verb
            self.args = args
        }
    }

    private static let saves = "saves at once"
    private static let clipboard = "saves at once, in the history's file"
    private static let thisMac = "saves at once, in this Mac's own settings"
    private static let session = "lasts this session; no file stores it"
    private static let itself = "is the keep or its twin"

    /// The rows whose command writes a file; every other is run.
    static var writing: Set<String> {
        Set(
            unkept.filter {
                [saves, clipboard, thisMac, itself].contains($0.value)
            }
            .keys
        )
    }

    /// The setting commands no keep stores, each with its reason.
    static let unkept: [String: String] = [
        KiwiCore.keepSettingsCommand: itself,
        KiwiCore.revertSettingsCommand: itself,
        "set_tiling": session,
        "enable_wake_restore": session,
        "set_wake_restore_delay": session,
        "animations.set_size_policy": session,
        "animations.set_size_rate": session,
        "set_default_profile": saves,
        "bind_profile_to_desktop": saves,
        "unbind_profile_from_desktop": saves,
        KiwiCore.renameSpaceCommand: saves,
        KiwiCore.moveSpaceCommand: saves,
        KiwiCore.renameLineupCommand: saves,
        KiwiCore.moveLineupCommand: saves,
        "kiwivision.rename_lens": saves,
        "look.save": saves,
        "look.rename": saves,
        "look.delete": saves,
        KiwiCore.setLookWallpaperCommand: saves,
        KiwiCore.setLookSharedCommand: saves,
        "palette.save": saves,
        "palette.rename": saves,
        "palette.delete": saves,
        KiwiCore.addLayerCommand: saves,
        KiwiCore.renameLayerCommand: saves,
        KiwiCore.setLayerIconCommand: saves,
        KiwiCore.deleteLayerCommand: saves,
        KiwiCore.restoreShortcutsCommand: saves,
        KiwiCore.setShortcutBaseCommand: saves,
        KiwiCore.setReachCommand: saves,
        "shortcut.set": saves,
        "shortcut.set_sequence_key": saves,
        "shortcut.name_sequence_key": saves,
        "shortcut.remove": saves,
        "shortcut.remove_sequence": saves,
        "shortcut.remove_sequence_key": saves,
        KiwiCore.setLanguageCommand: thisMac,
        KiwiCore.setAppAppearanceCommand: thisMac,
        KiwiCore.setOpenAtLoginCommand: thisMac,
        KiwiCore.setAutoInstallCommand: thisMac,
        KiwiCore.setSyncFolderCommand: thisMac,
        KiwiCore.setSyncFollowingCommand: thisMac,
        "clipboard.set_remove_after": clipboard,
        "clipboard.set_history_limit": clipboard,
        "clipboard.set_skip_larger_than": clipboard,
        "clipboard.set_merge_within": clipboard,
        "clipboard.set_skip_apps": clipboard,
        "clipboard.set_record_remote_copies": clipboard,
    ]

    /// The setters with one value to give, so none can change it.
    static let oneValue: Set<String> = ["quit.set_layout"]

    /// One surface's Liquid Glass: the shared look writes every
    /// surface's from its one switch (#1307), so only a profile with
    /// its own look stores it.
    static let ownLook: Set<String> = [
        "drag.set_liquid_glass", "set_shortcut_panel_liquid_glass",
        "sticky.set_liquid_glass",
    ]

    /// The rows safe to run, in order: each writes its value and no
    /// file.
    static let unreported = [
        Call("set_tiling", [.bool(false)]),
        Call("enable_wake_restore", [.bool(false)]),
        Call("set_wake_restore_delay", [.number(900)]),
        Call("animations.set_size_rate", [.number(20)]),
        Call(
            "animations.set_size_policy",
            [.string(SizePolicy.allCases[0].rawValue)]
        ),
    ]

    /// The commands whose value `save_profile` alone stores (#4480),
    /// in order: each is reported and refused with that reason.
    static let savedWithProfile = [
        Call("pin_space_to_display", [one, .number(1)]),
        Call(KiwiCore.renumberScreenCommand, [.number(1), .number(2)]),
        Call("unpin_space", [one]),
    ]

    private static let lineup: [JSONValue] = [
        .string("Desk"), .object(["1/1": one]),
    ]

    private static let app: JSONValue = .string("com.example.app")
    private static let one: JSONValue = .string("1")
    private static let lens: JSONValue = .object([
        "name": .string("Writing"), "apps": .array([app]),
    ])
    private static let split: [JSONValue] = [
        one, .string("side_by_side"), .number(1500), .number(1500),
    ]

    static let calls: [String: [JSONValue]] = [
        "set_mode_cycle": [.string("grid"), .string("track")],
        "set_float_size": [.number(640), .number(480)],
        "set_space_icon": [one, .string("star")],
        // Not `split`, which the name's set-up keeps.
        "set_display_areas": [
            one, .string("side_by_side"), .number(1000), .number(2000),
        ],
        "set_display_area_name": [.string("1#1"), .string("Notes")],
        "tiling.set_start": [.bool(false)],
        "maximize.set_share_override": [
            one, .string("width"), .number(0.5),
        ],
        "maximize.set_anchor_override": [one, .string("in_place")],
        "border.fit_gaps": [.number(7)],
        "reset_space_overrides": [one],
        "define_lineup": lineup,
        "delete_lineup": [.string("Desk")],
        "app_rule.set_space": [app, one],
        "app_rule.remove_space": [app],
        "app_rule.set_float": [app],
        "app_rule.remove_float": [app],
        "app_rule.set_tile": [app],
        "app_rule.remove_tile": [app],
        KiwiCore.restoreGesturesCommand: [.string("trackpad")],
        "gesture.bind": [
            .string("tap5"), .string(""),
            .string("KiwiDesk.cycle_mode()"),
        ],
        "gesture.unbind": [.string("tap3"), .string("")],
        "kiwishelf.set_font_family": [.string("Menlo")],
        "kiwivision.set_never_dimmed": [app],
        "kiwivision.define_lens": [lens],
        "kiwivision.delete_lens": [.string("Writing")],
        "kiwihub.set_key": [.string("up"), .string("ctrl+n")],
        "kiwihub.set_side_order": [.string("view")],
        "kiwihub.set_space_parts": [.string("layout")],
        "space_overview.set_space_size": [.string("60%")],
        "kiwihub.set_window_rule": [app, .string("search")],
        "kiwihub.remove_window_rule": [app],
    ]

    /// What a command needs in place first, kept before it runs.
    static let setup: [String: [Call]] = [
        "set_display_area_name": [Call("set_display_areas", split)],
        "reset_space_overrides": [
            Call("stack.set_master_ratio_override", [one, .number(0.35)])
        ],
        "delete_lineup": [Call("define_lineup", lineup)],
        "app_rule.remove_space": [Call("app_rule.set_space", [app, one])],
        "app_rule.remove_float": [Call("app_rule.set_float", [app])],
        "kiwihub.remove_window_rule": [
            Call("kiwihub.set_window_rule", [app, .string("search")])
        ],
        "app_rule.remove_tile": [Call("app_rule.set_tile", [app])],
        KiwiCore.restoreGesturesCommand: [
            Call("gesture.unbind", [.string("tap3"), .string("")])
        ],
        "kiwivision.delete_lens": [Call("kiwivision.define_lens", [lens])],
    ]

    /// Argument lists to try in order: the first may be the value
    /// already set, or one past a command's range.
    @MainActor
    static func candidates(
        for verb: String,
        in core: KiwiCore
    ) -> [[JSONValue]] {
        if let call = calls[verb] { return [call] }
        if verb == "look.apply" {
            return core.bundledLooks.map { [.string($0.name)] }
        }
        if verb == "palette.apply" {
            return core.bundledPalettes.map { [.string($0.name)] }
        }
        let record = APIReference.entry(named: verb)?.record
        let required = (record?.arguments ?? []).filter { !$0.isOptional }
        return (0..<8).map { turn in
            required.map { value(of: $0.kind, turn: turn) }
        }
    }

    private static func value(
        of kind: APIArgumentKind,
        turn: Int
    ) -> JSONValue {
        func pick<T>(_ values: [T]) -> T { values[turn % values.count] }
        switch kind {
        case .number: return .number(pick([0.4, 3, 30, 120, 0.7, 1, 9, 250]))
        case .integer: return .number(pick([3, 2, 30, 120, 1, 9, 250, 5]))
        case .boolean: return .bool(turn % 2 == 0)
        case .color: return .string(pick(["#12345678", "#87654321"]))
        case .space: return .string("1")
        case .text: return .string("probe")
        case .choice(let choice): return .string(pick(choice.values))
        case .desktop, .window: return .number(1)
        case .callback, .table: return .null
        }
    }
}
