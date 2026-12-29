import Foundation

/// The GUI's answer to `set_install_updates_automatically` (#4366);
/// Core words it.
public enum AutoInstallAnswer: Equatable, Sendable {
    /// Written; the value the update channel kept.
    case kept(Bool)
    /// Automatic checks are off, and the switch needs them.
    case checksOff
    /// A package manager installs this copy's updates.
    case managed(by: String)
    /// No update channel, as in a bare run.
    case unavailable
}

/// The General page's app-wide switches and the Screens page's shift
/// (#4366).
extension KiwiCore {
    nonisolated static let setLanguageCommand = "set_language"
    nonisolated static let setAppAppearanceCommand = "set_app_appearance"
    nonisolated static let setOpenAtLoginCommand = "set_open_at_login"
    nonisolated static let setAutoInstallCommand =
        "set_install_updates_automatically"
    nonisolated static let shiftScreensCommand = "shift_screens"

    func setLanguage(_ args: [JSONValue]) -> CommandResponse {
        // `available` lists the catalogs, and English is none.
        let codes =
            ["system", "en"] + LocalizationManager.shared.available
        guard let code = args.first?.stringValue, codes.contains(code)
        else {
            return .fail("expected \(codes.joined(separator: "|"))")
        }
        appVerbs.setLanguage(code == "system" ? nil : code)
        return .ok()
    }

    func setAppAppearance(_ args: [JSONValue]) -> CommandResponse {
        guard
            let choice = args.first?.stringValue
                .flatMap(AppearanceChoice.init)
        else { return .expected(AppearanceChoice.self) }
        uiBridge.onSetAppAppearance(choice)
        return .ok()
    }

    /// macOS's own approval of the item stays with the user: the
    /// reply says so and is no failure.
    func setOpenAtLogin(_ args: [JSONValue]) -> CommandResponse {
        guard let enabled = args.first?.boolValue else {
            return .fail("expected boolean")
        }
        if let refusal = TestDesk.refusal(
            "the login item",
            active: appVerbs.onTestDesk
        ) {
            return .fail(refusal)
        }
        return replyLater(Self.setOpenAtLoginCommand, args) { core in
            let before = await core.appVerbs.readAutoStart()
            if let refusal = Self.loginItemRefusal(before) {
                return refusal
            }
            let after = await core.appVerbs.writeLoginItem(enabled)
            core.settingsLink.onAutoStartChanged()
            guard after.level.opensAtLogin == enabled else {
                return .fail("macOS did not change the login item")
            }
            let state =
                !enabled
                ? "off" : after.requiresApproval ? "requires_approval" : "on"
            return .ok(.object(["state": .string(state)]))
        }
    }

    private static func loginItemRefusal(
        _ status: AutoStartStatus
    ) -> CommandResponse? {
        switch status.unavailable {
        case .notBundled:
            return .fail("only the KiwiDesk app can open at login")
        case .translocated:
            return .fail(
                "move KiwiDesk to the Applications folder first; this "
                    + "copy runs from a temporary location"
            )
        case nil: break
        }
        guard status.level != .atLoginWithAutoRestart else {
            return .fail(
                "the KiwiDesk service opens it at login; stop that with "
                    + "kiwidesk service stop"
            )
        }
        return nil
    }

    func setAutoInstall(_ args: [JSONValue]) -> CommandResponse {
        guard let enabled = args.first?.boolValue else {
            return .fail("expected boolean")
        }
        switch uiBridge.onSetInstallUpdatesAutomatically(enabled) {
        case .kept(enabled): return .ok()
        case .kept: return .fail("the update settings did not change")
        case .checksOff:
            return .fail(
                "KiwiDesk can only install updates by itself while it "
                    + "checks for them by itself"
            )
        case .managed(let manager):
            return .fail(
                "\(manager) installs this copy's updates, so update "
                    + "KiwiDesk through \(manager)"
            )
        case .unavailable:
            return .fail("updates are not available in this copy")
        }
    }

    /// The Screens page's Shift: makes the one offer's moves and
    /// files the yes, as the page does.
    func shiftScreens() -> CommandResponse {
        let screens = arrangedScreens()
        // Empty is unreadable, never "no screen is boxed in".
        guard !screens.isEmpty else {
            return .fail("the screen arrangement could not be read")
        }
        guard let offer = ScreenShiftPlan.offer(screens) else {
            return .ok(.object(["shifted": .array([])]))
        }
        guard !offer.shifts.isEmpty else {
            return .fail(
                "no shift gives every screen a free bottom corner"
            )
        }
        guard
            applyScreenShift(offer, filing: appVerbs.fileShiftAnswer)
        else {
            return .fail("macOS did not take the new arrangement")
        }
        let moved = offer.shifts.map { shift in
            JSONValue.object([
                "name": .string(
                    screens.first { $0.id == shift.screen }?.name ?? ""
                ),
                "dx": .number(shift.delta.dx),
                "dy": .number(shift.delta.dy),
            ])
        }
        return .ok(.object(["shifted": .array(moved)]))
    }
}
