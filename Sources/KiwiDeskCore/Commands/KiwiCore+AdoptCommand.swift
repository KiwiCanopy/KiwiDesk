import Foundation

/// `adopt_config` (#4372): the Lua editor's Adopt into the GUI from
/// the command line.
extension KiwiCore {
    nonisolated static let adoptConfigCommand = "adopt_config"

    private static let alreadyManaged =
        "Settings already manages this configuration"

    func runAdoptConfig() -> CommandResponse {
        guard !isGuiManaged else { return .fail(Self.alreadyManaged) }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        // The file decides from here on, so the checks below judge the
        // one on disk.
        reloadChangedInitLua()
        guard !isGuiManaged else { return .fail(Self.alreadyManaged) }
        // A file that stopped halfway would lose the settings after
        // the error.
        guard !configIssues.contains(where: \.stopsInitLua) else {
            return .fail(
                "init.lua has an error; fix it and run reload_config "
                    + "first"
            )
        }
        guard let classify = settingsLink.classifyShortcuts else {
            return .fail("only the running KiwiDesk app can adopt init.lua")
        }
        do {
            let adoption = try adoptConfigIntoGui(classifying: classify)
            settingsLink.onConfigAdopted(adoption.dropped)
            let leftOut = adoption.dropped.map { entry in
                JSONValue.object([
                    "chord": .string(entry.dropped.combo),
                    "lua": .string(entry.dropped.lua),
                    "kept_chord": .string(entry.kept.combo),
                ])
            }
            return .ok(.object(["left_out": .array(leftOut)]))
        } catch let newer as NewerFormatOnDisk {
            return .fail(
                "a newer KiwiDesk wrote \(newer.fileName); update "
                    + "KiwiDesk on this Mac"
            )
        } catch {
            return .fail("adopting init.lua failed: \(error)")
        }
    }
}

extension ConfigIssue {
    /// Whether `init.lua` did not run to its end.
    fileprivate var stopsInitLua: Bool {
        switch kind {
        case .luaError, .luaVMUnavailable: return true
        default: return false
        }
    }
}
