import Foundation

/// The look that survives where a profile starts to follow the shared
/// one (#4368): the page's Use and Make.
public enum SharedLookKeep: String, CaseIterable, Sendable {
    case shared
    /// Every follower then wears the profile's look.
    case profile
}

/// `look.set_shared` (#4368), the Looks page's switch through the one
/// `saveLookReach`. CLI only: it writes profile files.
extension KiwiCore {
    nonisolated public static let setLookSharedCommand = "look.set_shared"

    func runSetLookShared(_ args: [JSONValue]) -> CommandResponse {
        guard let typed = Self.libraryName(args) else {
            return .fail("expected profile name")
        }
        guard args.count > 1, let follows = args[1].boolValue else {
            return .fail("expected boolean")
        }
        var keep = SharedLookKeep.shared
        if args.count > 2 {
            guard follows else {
                return .fail(
                    "only a profile that starts to share names a look"
                )
            }
            guard
                let named = args[2].stringValue
                    .flatMap(SharedLookKeep.init)
            else { return .expected(SharedLookKeep.self) }
            keep = named
        }
        let name = profiles.storedName(typed)
        let profile: Profile
        do {
            profile = try profiles.read(name: name)
        } catch {
            return .fail("\(error)")
        }
        guard (profile.look == nil) != follows else { return .ok() }
        if let refusal = lookSwitchRefusal { return refusal }
        // The stored look: live changes were refused above.
        let sharing =
            keep == .profile
            ? (
                profile: name,
                look: LookBody(of: resolvedSettings(of: profile))
            ) : nil
        // A write that stops halfway has changed files too.
        defer { settingsLink.onProfilesChanged(.listed) }
        do {
            try saveLookReach([name: follows], sharing: sharing)
        } catch LookReachError.sharedLookNotWritten {
            return .fail("the shared look could not be written")
        } catch {
            return .fail("\(error)")
        }
        return .ok()
    }

    /// Why the switch waits, as the page's does.
    private var lookSwitchRefusal: CommandResponse? {
        guard isGuiManaged else {
            return .fail("init.lua owns the settings; edit it instead")
        }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        guard unsavedLiveSettings()?.holdsLookSwitch != true else {
            return .fail(
                "live settings are not saved; run keep_settings or "
                    + "revert_settings first"
            )
        }
        return nil
    }
}
