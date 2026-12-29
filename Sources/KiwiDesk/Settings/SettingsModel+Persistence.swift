import Foundation
import KiwiDeskCore

/// Configuration persistence, revert, and GUI adoption actions
/// for SettingsModel.
extension SettingsModel {
    /// Writes raw Lua editor buffer to disk and reloads runtime state.
    /// Refuses when init.lua changed on disk since the buffer was
    /// loaded, rather than overwriting that edit (#2206).
    func saveLuaSource() {
        if luaChangedOnDisk {
            profileWarning = L(
                "lua_editor.changed_on_disk",
                "init.lua was changed outside Settings while you "
                    + "were editing, so saving would overwrite it. "
                    + "%1$@, then make your edits again.",
                L("footer.revert", "Revert")
            )
            return
        }
        do {
            try luaSource.write(
                to: configURL,
                atomically: true,
                encoding: .utf8
            )
            core.withUserMotion { core.loadConfig() }
            reload()
            // Free-form Lua isn't checked at input time, so set or
            // clear the conflict banner from the reloaded config.
            warnIfAnyConflict()
        } catch {
            profileWarning = ProfileFailure.savingFailed(
                NewerFormatText.detail(error)
            )
            core.onLog("settings save failed: \(error)")
        }
    }

    /// Whether init.lua on disk differs from what the Lua buffer
    /// was loaded from (#2206). Live target only: a stored
    /// profile's page carries no buffer.
    var luaChangedOnDisk: Bool {
        guard target == .live, editingLua else { return false }
        let onDisk =
            (try? String(contentsOf: configURL, encoding: .utf8)) ?? ""
        return onDisk != cleanLuaSource
    }

    /// Discards the staged draft. Model-only, as before #123
    /// and again since #1179: a layout picked outside Settings is the
    /// session's, not the draft's, so Revert has nothing to say
    /// about it — ending a temporary layout is the quick menu's
    /// job (switch back, or Keep). A failed Save's warning goes with
    /// the draft.
    func revert() {
        profileWarning = nil
        reload()
    }

    /// Adopts hand-written config into GUI management
    /// (`KiwiCore.adoptConfigIntoGui`), and opens Shortcuts when a
    /// chord was left out so its note is seen (#1807).
    func adoptIntoGui() {
        profileWarning = nil
        do {
            let adoption = try core.adoptConfigIntoGui {
                KeybindingImportClassifier.classify(
                    &$0,
                    secondKeys: .filed(except: [])
                )
            }
            showAdopted(adoption.dropped)
            if !adoption.dropped.isEmpty {
                land(on: SettingsAnchor(destination: .shortcuts))
            }
        } catch {
            profileWarning = L(
                "lua_editor.adopt_failed",
                "Adopting init.lua failed: %1$@",
                NewerFormatText.detail(error)
            )
            core.onLog("adopt failed: \(error)")
        }
    }

    /// Shows a configuration just adopted, by the button or by
    /// `adopt_config` (#4372), which changes no page.
    func showAdopted(_ dropped: [NavigationChords.Dropped]) {
        profileWarning = nil
        showLuaEditor = false
        reload()
        droppedChords = dropped
        // Adopt recovers the file's keybindings (see
        // adoptConfigIntoGui / recoverKeybindings), so a conflict can
        // arrive with the seeded config: set or clear the banner from
        // the result, matching the Lua-editor save path.
        warnIfAnyConflict()
    }
}
