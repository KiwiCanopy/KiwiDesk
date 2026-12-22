import Foundation

/// The bridge's operations as `self_test` probes them (#1889):
/// one row per `Operation`, so a new operation is probed by being
/// declared. A read is dispatched and checked against the C
/// reader; a write is looked up and never dispatched.
extension WMBridge {
    static func selfTestProbes(
        _ context: PrivatePathContext
    ) -> [PrivatePathProbe] {
        Operation.allCases.map { operation in
            let resolved: @MainActor () -> Bool = {
                resolve(operation) != nil
            }
            guard operation.isRead else {
                return .write(
                    operation.rawValue,
                    kind: .bridgeClass,
                    home: "WMBridge",
                    resolved: resolved
                )
            }
            return .read(
                operation.rawValue,
                kind: .bridgeClass,
                home: "WMBridge",
                resolved: resolved,
                verify: { verify(operation, context) }
            )
        }
    }

    private static func verify(
        _ operation: Operation,
        _ context: PrivatePathContext
    ) -> PrivatePathVerdict {
        switch operation {
        case .copyManagedDisplaySpaces:
            // Against the C reader on purpose: this row compares
            // the two symbols, so no pin may stand in (#4171).
            return PrivatePathVerify.bridgeSpaces(
                managedDisplaySpaces(),
                against: NativeSpaces.allSpaces()
            )
        case .spaceCopyName, .spaceCopyValues:
            // Liveness only: the bridge is these values' one reader.
            guard let active = context.activeSpace() else {
                return .inconclusive("no active Space to read")
            }
            return operation == .spaceCopyName
                ? PrivatePathVerify.answered(
                    name(of: active),
                    "Space \(active) answered its name"
                )
                : PrivatePathVerify.answered(
                    values(of: active),
                    "Space \(active) answered its values"
                )
        case .copySpacesForWindows:
            guard let own = context.ownWindow() else {
                return PrivatePathVerify.noOwnWindow
            }
            let id = WindowID(own.id)
            return PrivatePathVerify.bridgeWindowSpaces(
                spaces(for: [id]),
                against: context.spaceOfWindow(id),
                of: own
            )
        // Writes never reach `verify`: `selfTestProbes` builds them
        // with `.write`. Listed so a new case needs a ruling here.
        case .moveWindowsToManagedSpace, .addWindowsToSpaces,
            .removeWindowsFromSpaces, .managedDisplaySetCurrentSpace,
            .hideSpaces, .spaceCreate, .spaceDestroy, .spaceSetName,
            .spaceSetValues:
            return .unexercised
        }
    }
}
