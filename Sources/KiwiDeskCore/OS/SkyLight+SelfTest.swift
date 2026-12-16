import CoreGraphics
import Foundation

/// SkyLight's `dlsym` symbols as `self_test` probes them (#1889):
/// each row is named and judged by the `PrivateSymbol` this home
/// holds, and a read is checked against a second reader where one
/// exists — or says it is liveness only.
extension SkyLight {
    @MainActor
    static func selfTestProbes(
        _ context: PrivatePathContext
    ) -> [PrivatePathProbe] {
        spaceProbes() + writeProbes() + windowProbes(context)
            + desktopKeyProbes() + hotkeyProbes()
    }

    @MainActor
    private static func spaceProbes() -> [PrivatePathProbe] {
        let home = "SkyLight"
        return [
            // Liveness only: nothing else reads the connection.
            .read(mainConnectionSymbol.resolution, home: home) {
                PrivatePathVerify.connection(connection)
            },
            .read(getActiveSpaceSymbol.resolution, home: home) {
                PrivatePathVerify.activeSpace(
                    NativeSpaces.activeSpaceID(),
                    in: NativeSpaces.allSpaces()
                )
            },
            // Liveness only here; the bridge row compares the two.
            .read(copyManagedDisplaySpacesSymbol.resolution, home: home) {
                PrivatePathVerify.managedSpaces(NativeSpaces.allSpaces())
            },
            .read(displayCurrentSpaceSymbol.resolution, home: home) {
                PrivatePathVerify.currentSpaces(
                    { NativeSpaces.currentSpace(displayUUID: $0) },
                    in: NativeSpaces.allSpaces()
                )
            },
        ]
    }

    /// Liveness only: no public call names the desktop's window.
    @MainActor
    private static func desktopKeyProbes() -> [PrivatePathProbe] {
        let home = "SkyLight"
        return [
            .read(roleWindowsSymbol.resolution, home: home) {
                let window = NativeSpaces.mainDisplayUUID()
                    .flatMap { desktopWindow(displayUUID: $0) }
                return PrivatePathVerify.answered(
                    window,
                    "desktop window \(window ?? 0)"
                )
            },
            .read(processForPIDSymbol.resolution, home: home) {
                PrivatePathVerify.answered(
                    processSerial(of: getpid()),
                    "KiwiDesk's own process"
                )
            },
        ]
    }

    /// Liveness only: nothing public reads a shortcut's live state.
    @MainActor
    private static func hotkeyProbes() -> [PrivatePathProbe] {
        let home = "SkyLight"
        let id = DesktopKeyPress.hotkeyID(1)
        return [
            .read(isSymbolicHotkeyEnabledSymbol.resolution, home: home) {
                PrivatePathVerify.answered(
                    symbolicHotkeyEnabled(id),
                    "whether Switch to Desktop 1 is on"
                )
            },
            .read(getSymbolicHotkeyValueSymbol.resolution, home: home) {
                PrivatePathVerify.answered(
                    symbolicHotkeyChord(id),
                    "the keys of Switch to Desktop 1"
                )
            },
        ]
    }

    /// Writes the read-only run looks up and never calls.
    @MainActor
    private static func writeProbes() -> [PrivatePathProbe] {
        [
            disableUpdateSymbol.resolution,
            reenableUpdateSymbol.resolution,
            setConnectionPropertySymbol.resolution,
            transactionCreateSymbol.resolution,
            transactionCommitSymbol.resolution,
            transactionMoveSymbol.resolution,
            setFrontProcessSymbol.resolution,
            postEventRecordSymbol.resolution,
            setSymbolicHotkeyEnabledSymbol.resolution,
            processAssignToSpaceSymbol.resolution,
        ].map { PrivatePathProbe.write($0, home: "SkyLight") }
    }

    @MainActor
    private static func windowProbes(
        _ context: PrivatePathContext
    ) -> [PrivatePathProbe] {
        let home = "SkyLight"
        // Liveness only: no public reading of a window's radius.
        let radius: @MainActor () -> PrivatePathVerdict = {
            guard let own = context.ownWindow() else {
                return PrivatePathVerify.noOwnWindow
            }
            guard let value = windowCornerRadius(own.id) else {
                return .inconclusive(
                    "window \(own.id) answered no radius"
                )
            }
            return .answered("window \(own.id): radius \(Int(value))")
        }
        let radiusSymbols = [
            windowQueryWindowsSymbol.resolution,
            queryResultCopyWindowsSymbol.resolution,
            iteratorGetCountSymbol.resolution,
            iteratorAdvanceSymbol.resolution,
            iteratorGetCornerRadiiSymbol.resolution,
        ]
        return [
            .read(getWindowBoundsSymbol.resolution, home: home) {
                let own = context.ownWindow()
                return PrivatePathVerify.bounds(
                    own.flatMap { windowBounds($0.id) },
                    of: own
                )
            },
            .read(getWindowLevelSymbol.resolution, home: home) {
                let own = context.ownWindow()
                return PrivatePathVerify.level(
                    own.flatMap { windowLevel($0.id) },
                    of: own
                )
            },
            .read(windowIsOrderedInSymbol.resolution, home: home) {
                let own = context.ownWindow()
                return PrivatePathVerify.onScreen(
                    own.flatMap { windowOrderedIn($0.id) },
                    of: own
                )
            },
            // Positive only: no own window is ordered in off
            // screen; the composite the gate reads is judged.
            .read(windowIsVisibleSymbol.resolution, home: home) {
                let own = context.ownWindow()
                return PrivatePathVerify.onScreen(
                    own.flatMap { windowOnScreen($0.id) },
                    of: own
                )
            },
            .read(
                copyWindowsWithOptionsAndTagsSymbol.resolution,
                home: home
            ) {
                PrivatePathVerify.census(
                    context.census(),
                    of: context.ownWindow()
                )
            },
            // Liveness only: the bridge row compares the two.
            .read(copySpacesForWindowsSymbol.resolution, home: home) {
                let own = context.ownWindow()
                return PrivatePathVerify.hostedSpace(
                    own.map { context.spaceOfWindow(WindowID($0.id)) }
                        ?? .unavailable,
                    of: own
                )
            },
        ]
            + radiusSymbols.map {
                .read($0, home: home, verify: radius)
            }
    }
}
