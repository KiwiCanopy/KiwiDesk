import Foundation

@testable import KiwiDeskCore

/// `makeTestCore`'s compositor and Desktop pins (#1146, #1147,
/// #2937) and its keyboard-layout pin (#3599), split from
/// `TestCore.swift` at the 350-line ceiling and twinned like it
/// (`MachineTouchTests`).
@MainActor
func pinDesktopReads(_ core: KiwiCore) {
    // Same class, sixth time (#1146): the compositor reads behind the
    // gone classifier, the away ledger, the heal stand-down and the
    // shelf stand-down's host Space (#2937) default LIVE. Pin "no
    // compositor", and the Desktop reading to no reading unless a
    // suite states a topology override, whose unstated reads stay
    // live (`NativeSpaces.desktopSnapshot`).
    core.desktopMemory.readWindowSpace = { _ in .unavailable }
    core.desktopMemory.readWindowOwners = { [:] }
    core.desktopMemory.readOffShown = { _ in false }
    core.desktopMemory.liveSpaceIsUser = { _ in true }
    // A raise sequence's AX raises and stacking read (#3826): every
    // element reads own, so nothing is drained off the main actor.
    core.zOrderMachine.raise = { _, _ in }
    core.zOrderMachine.stacking = { [] }
    core.zOrderMachine.isForeign = { _ in false }
    // The two reads behind every stand-down and the cold-start bar
    // (#3442): a display's UUID read once per process, and the
    // active Space a user Desktop: a test wanting another answer pins
    // it on its own core (#4156).
    core.desktopMemory.readDisplayUUID = { display in
        guard NativeSpaces.displayUUIDOverride == nil else {
            return NativeSpaces.displayUUID(for: display)
        }
        if let known = testDisplayUUIDs[display] { return known }
        let live = NativeSpaces.displayUUID(for: display)
        testDisplayUUIDs[display] = live
        return live
    }
    core.desktopMemory.readActiveSpaceIsUser = { true }
    core.desktopMemory.readDesktops = { [unowned core] in
        statesNoTopology(core)
            ? DesktopSnapshot(
                authority: nil,
                mainUUID: nil,
                mainCurrentSpace: nil,
                currentSpaces: [:],
                spaces: []
            )
            : core.desktopMemory.topology.desktopSnapshot()
    }
    // The Displays arrangement (#2756): no screens to read, and a
    // write that never reaches the host's screens.
    core.tiler.readArrangement = { _ in [] }
    core.tiler.writeArrangement = { _ in false }
    core.windowIsOnScreen = { _ in nil }
    core.openOrFocus.activationStaysHere = { _ in true }
    // The window actions press another app's AX element (#1518), and
    // KiwiHub's hide hides the real process (#3951).
    core.windowActions.newWindow = { _, _ in }
    core.windowActions.close = { _, _ in }
    core.windowActions.minimize = { _, _ in }
    core.windowActions.closeUntracked = { _, _, _ in }
    core.windowActions.closeAway = { _, _, _ in }
    core.windowActions.closeOwn = { _, _ in }
    core.windowActions.setHidden = { _, _ in }
    core.windowIsOnShownDesktop = { _ in nil }
    core.vision.listWindows = { [] }
    core.vision.windowLevel = { _ in nil }
    core.desktopMemory.readCensus = { _ in nil }
    // Same class, seventh time (#1147): the Desktop stamp write
    // defaults LIVE, and a fixture space id is a real Desktop id
    // on the host — Desktop 1 is id 1 — so any suite that boots a
    // core or switches Desktops would stamp the developer's own
    // Desktops through the real bridge. Pin "the write is
    // refused", which is exactly the bridge-absent host; the
    // stamping suite takes the live writer back explicitly, with
    // the bridge itself faked.
    core.desktopMemory.writeStamp = { _, _ in false }
    // Same class (#3931): a press of macOS's own shortcut would
    // switch the developer's Desktop. A suite stating its seams
    // turns it on.
    core.desktopMemory.keyPress.isAvailable = { false }
    // And a whole app's move (#3943), which a fixture pid could name.
    core.desktopMemory.appMove.isAvailable = { false }
    core.desktopMemory.appMove.listed = { _ in [] }
    core.desktopMemory.keyPress.readOwed = { [] }
    core.desktopMemory.keyPress.writeOwed = { _ in }
    // A look's picture set (#3478) is a write macOS keeps.
    core.lookWallpaperSeams.desk = .refused
    core.lookWallpaperSeams.trash = {
        try FileManager.default.removeItem(at: $0)
    }
    // The host's keyboard layout picks the undo seed's key (#3599):
    // pinned to a US board, so a QWERTZ developer seeds `z` too.
    core.keyCodeTyping = { KeyCombo.keyCodes[$0] }
}

/// Whether a suite states no topology, on its core or through a
/// process-wide override the live reading takes, so
/// `pinDesktopReads` hands it no reading (#4171).
@MainActor
private func statesNoTopology(_ core: KiwiCore) -> Bool {
    !core.desktopMemory.topology.isPinned
        && NativeSpaces.spacesOverride == nil
        && NativeSpaces.activeSpaceIDOverride == nil
        && NativeSpaces.activeDesktopNumberOverride == nil
        && NativeSpaces.mainDisplayUUIDOverride == nil
}

/// `pinDesktopReads`' per-process memo of each display's UUID.
@MainActor private var testDisplayUUIDs: [DisplayID: String?] = [:]
