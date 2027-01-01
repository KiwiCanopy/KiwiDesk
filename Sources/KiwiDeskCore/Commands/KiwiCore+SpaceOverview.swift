import Foundation

extension KiwiCore {
    /// The Lua the Space overview's shortcut runs (#4528).
    public nonisolated static let spaceOverviewLua = "space_overview.show()"

    /// The `space_overview.*` verbs (#4528). `show` opens the overview
    /// or closes it, through `uiBridge`; the setters write app-wide
    /// values the next opening reads. No window moves, so no retile.
    func spaceOverviewCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case "space_overview.show":
            if mouse.gestures.isRunningLua, mouse.gestures.closeKiwiHub() {
                return .ok()
            }
            uiBridge.onSpaceOverviewShow()
        case "space_overview.open_permission":
            return openPicturePermissionCommand()
        case "space_overview.set_space_size":
            guard let size = Self.spaceOverviewSize(args.first) else {
                return .fail("expected points above 0 or \"NN%\"")
            }
            setAppWide(persisting: false) { $0.spaceOverviewSize = size }
        case "space_overview.set_show_names":
            guard let on = args.first?.boolValue else {
                return .fail("expected boolean")
            }
            setAppWide(persisting: false) { $0.spaceOverviewShowNames = on }
        case "space_overview.set_screens":
            guard
                let screens = args.first?.stringValue
                    .flatMap(SpaceOverviewScreens.init(rawValue:))
            else { return .expected(SpaceOverviewScreens.self) }
            setAppWide(persisting: false) {
                $0.spaceOverviewScreens = screens
            }
        default:
            return .fail("unknown command: \(command)")
        }
        return .ok()
    }

    /// Refused while the config loads: a line of `init.lua` would open
    /// System Settings at every reload.
    private func openPicturePermissionCommand() -> CommandResponse {
        guard !configLoading else {
            return .fail(
                "space_overview.open_permission runs from a shortcut or "
                    + "an event, never while the config loads"
            )
        }
        let step = openPicturePermission()
        let note =
            switch step {
            case .none: "Live window previews are already on."
            case .request:
                "Live window previews are off: macOS is asking the user to "
                    + "allow screen recording for KiwiDesk."
            case .systemSettings:
                "Live window previews are off: the user can switch "
                    + "KiwiDesk on in the System Settings page that was "
                    + "just opened, under Screen & System Audio Recording."
            }
        return .ok(
            .object([
                "window_previews": windowPreviewsJSON(),
                "opened": .string(step.rawValue),
                "note": .string(note),
            ])
        )
    }

    private static func spaceOverviewSize(
        _ value: JSONValue?
    ) -> SpaceOverviewSize? {
        if let points = value?.numberValue {
            return SpaceOverviewSize(points: points)
        }
        return value?.stringValue.flatMap(SpaceOverviewSize.init(percent:))
    }
}
