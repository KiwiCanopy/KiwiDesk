import Foundation

/// What a verb changed in the profile files or the screens' numbers
/// (#4360), so an open Settings draft follows it.
public enum ProfilesChange: Sendable, Equatable {
    case renamed(from: String, to: String)
    /// A screen setup changed hands, and the live pins may have too.
    case claimed
    /// A new file, or other numbers on the connected screens.
    case listed
}

/// Fired once a verb's change has landed.
public typealias ProfilesChanged = @MainActor (ProfilesChange) -> Void

/// The Profiles page's acts on stored profiles as commands (#4360),
/// each through the door Settings takes. English — a machine
/// contract (core-boundaries.md).
extension KiwiCore {
    /// CLI only (`cliOnly`): an `init.lua` calling it would rebuild
    /// the Starter on every load.
    nonisolated public static let restoreStarterCommand =
        "restore_starter"

    func profileFileCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        if command == Self.restoreStarterCommand {
            return runRestoreStarter()
        }
        guard let typed = args.first?.stringValue, !typed.isEmpty else {
            return .fail("expected profile name")
        }
        let name = storedProfileName(typed)
        if command == "claim_monitor_set" {
            return claimSetCommand(name, args.dropFirst())
        }
        let raw = args.count > 1 ? args[1].stringValue : nil
        let new = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let new, !new.isEmpty else {
            return .fail("expected new profile name")
        }
        do {
            if command == "rename_profile" {
                try renameProfile(from: name, to: new)
                settingsLink.onProfilesChanged(.renamed(from: name, to: new))
            } else {
                try duplicateProfile(named: name, as: new)
                settingsLink.onProfilesChanged(.listed)
            }
            return .ok()
        } catch {
            return .fail("\(error)")
        }
    }

    /// The stored spelling of `typed`: the disk finds a file whatever
    /// its letter case, and all that is keyed by name does not.
    private func storedProfileName(_ typed: String) -> String {
        let stored = profiles.list()
        guard !stored.contains(typed) else { return typed }
        return stored.first {
            $0.caseInsensitiveCompare(typed) == .orderedSame
        } ?? typed
    }

    /// Copies the stored profile `name`, file for file, as the
    /// dormant profile `new`; a taken name refuses, since a script
    /// named the copy it will load.
    func duplicateProfile(named name: String, as new: String) throws {
        guard !profiles.hasFile(named: new) else {
            throw ProfileError.nameTaken(new)
        }
        var copy = try profiles.read(name: name)
        _ = try writeCopy(&copy, requested: new)
    }

    /// Only a setup a profile holds, or the connected one, can be
    /// claimed: any other is a misspelled fingerprint.
    private func claimSetCommand(
        _ name: String,
        _ screens: ArraySlice<JSONValue>
    ) -> CommandResponse {
        let monitors = screens.compactMap(\.stringValue)
        guard !monitors.isEmpty, monitors.count == screens.count,
            !monitors.contains("")
        else {
            return .fail(
                "expected screen fingerprints (see list_monitor_sets)"
            )
        }
        let connected = isConnectedMonitorSet(monitors)
        guard connected || heldSet(matching: monitors) != nil else {
            return Self.refused(.unknown)
        }
        do {
            let released = try claimMonitorSet(monitors, for: name)
            settingsLink.onProfilesChanged(.claimed)
            return Self.claimResponse(
                released,
                claimant: name,
                connected: connected
            )
        } catch let claim as ProfileClaimFailed {
            settingsLink.onProfilesChanged(.claimed)
            return .fail("claimed: \(claim)")
        } catch {
            return .fail("\(error)")
        }
    }

    /// Restores the Starter file the Profiles page's Built-in row
    /// shows. Unlike its own Restore…, an open Settings keeps its
    /// unsaved edits.
    private func runRestoreStarter() -> CommandResponse {
        let starter = profiles.starterRow(
            connected: liveFingerprints.count,
            among: profiles.allProfiles()
        )
        guard let starter else {
            return .fail("there is no Starter profile to restore")
        }
        do {
            try restoreStarter(named: starter)
        } catch let claim as ProfileClaimFailed {
            settingsLink.onProfilesChanged(.listed)
            return .fail("restored: \(claim)")
        } catch {
            return .fail("\(error)")
        }
        settingsLink.onProfilesChanged(.listed)
        return .ok(.object(["profile": .string(starter)]))
    }
}
