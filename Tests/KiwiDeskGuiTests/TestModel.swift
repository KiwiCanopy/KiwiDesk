import Foundation

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The one way a GUI test builds a `SettingsModel` (#678
/// turn 9): the `preferences` seam gets a scratch store, so a
/// suite that drives the model dirty→clean (which retires the
/// first-run banner), flips the Settings mode or touches the
/// appearance never writes the developer's real defaults.
/// Same omission class as
/// `makeTestCore` — every forgotten call site re-enables a
/// process-global write — so `MachineTouchTests` pins every
/// `SettingsModel(` in this tree to this file. Its own file,
/// not `TestCore.swift`: that file's twin lives in the Core
/// target, which cannot see `SettingsModel`, and the twins are
/// pinned identical.
///
/// Pass `defaults:` to keep a handle for asserting persistence;
/// omitted, a fresh scratch store is minted per model. Pass
/// `root:` to store a Settings root first: a suite asserting the
/// save pill's per-setting rows names `.advanced`, since Simple
/// folds a look's rows into one (#2745).
@MainActor
func makeTestModel(
    core: KiwiCore? = nil,
    defaults: UserDefaults? = nil,
    root: SettingsRoot? = nil
) -> SettingsModel {
    let domain = defaults ?? makeScratchDefaults()
    if let root { SettingsRootPreference.write(root, to: domain) }
    let core = core ?? makeTestCore()
    // Settings reads the stored default, not the test core's Hidden
    // pin, so a clean profile stays clean (#2978).
    core.tiler.settings.kiwishelf.pocketVisibility =
        KiwiShelf().pocketVisibility
    let model = SettingsModel(
        core: core,
        preferences: domain
    )
    // Core stores the sync choices where the model reads them.
    core.sync.storeFollows = {
        SyncFolderLocation.storeFollows($0, in: domain)
    }
    core.sync.storeFolder = { SyncFolderLocation.store($0, in: domain) }
    core.sync.chosenFolder = { SyncFolderLocation.stored(in: domain) }
    core.sync.followedFolder = { SyncFolderLocation.followed(in: domain) }
    // #1105: never read the host's com.apple.symbolichotkeys —
    // nil answers mean shipped defaults, so verdicts here are
    // machine-independent. A suite testing the live-state seam
    // overrides `readSymbolicHotkey` per scenario.
    model.readSymbolicHotkey = { _ in nil }
    // #1365: never read the host's Desktop & Dock preferences —
    // `.absent` answers mean shipped defaults. A suite testing
    // the checklist overrides `readMacSetting` per scenario.
    model.readMacSetting = { _ in .absent }
    // #2092: never reach `SMAppService` — the live write registers
    // the calling process, the test helper, as a login item. Both
    // answer as a registerable copy would.
    core.appVerbs.writeLoginItem = { enabled in
        AutoStartStatus(
            level: enabled ? .atLogin : .off,
            unavailable: nil,
            requiresApproval: false
        )
    }
    core.appVerbs.readAutoStart = {
        AutoStartStatus(
            level: .atLogin,
            unavailable: nil,
            requiresApproval: false
        )
    }
    // #1145: pin the Desktop reach to none — an earlier bridge
    // suite's `classResolverOverride` can leave
    // `WMBridge.isAvailable`'s process cache true, so the init's own
    // read is order-dependent in a full run.
    model.desktopCapability = .noDesktops
    return model
}
