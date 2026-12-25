import Foundation

/// A Space added to or removed from the live profile's file
/// (#1790): `create_space`/`delete_space` with `profile`, the
/// bar's confirmed Delete and Settings ▸ Spaces' add button all
/// write here, through the live-write door.
extension KiwiCore {
    /// Why a Space cannot move into or out of the profile. English:
    /// the CLI's machine contract; the GUI greys by `canAddToProfile`.
    public enum ProfileScopeRefusal: Equatable, Error, CustomStringConvertible
    {
        case noProfile
        case declaredElsewhere(String)
        case held
        case notWritten
        /// No lineup `new_lineup` made has the name (#4234).
        case notATemporaryLineup
        /// The lineup is one for another number of screens.
        case otherCount
        /// The profile holds no setup of these screens to pin in.
        case otherScreens
        /// Each of the lineup's Spaces lies off its stored pin.
        case movedSpaces

        public var description: String {
            switch self {
            case .noProfile:
                return "no profile is live; save this setup as a profile first"
            case .declaredElsewhere(let source):
                return "\(source) declares this space; it is not the profile's"
            case .held:
                return "a held space goes home with its own profile"
            case .notWritten:
                return "the profile file was not written"
            case .notATemporaryLineup:
                return "no temporary lineup has this name"
            case .otherCount:
                return "the lineup is for another number of screens"
            case .otherScreens:
                return "the live profile has no setup for these screens"
            case .movedSpaces:
                return "the profile places these spaces on other screens"
            }
        }
    }

    /// Whether `id` could be added to the live profile now: it is
    /// temporary and a profile file is live. Settings greys its
    /// add button on this.
    public func canAddToProfile(_ id: SpaceID) -> Bool {
        isTemporary(id) && profiles.currentName != nil
    }

    /// Writes live Space `id` into the live profile — its place in
    /// the list, mode, pin and icon — and it stops being temporary.
    /// A Space the profile already declares is a no-op.
    func addToProfile(
        _ id: SpaceID
    ) -> Result<Void, ProfileScopeRefusal> {
        if let refusal = profileScopeRefusal(of: id) {
            return .failure(refusal)
        }
        guard state.workspaces[id] != nil,
            profiles.active?.declaredSpaces.contains(id) != true
        else { return .success(()) }
        let added = addition(
            of: id,
            to: profiles.active?.declaredSpaces ?? []
        )
        guard writeThroughLiveProfile(.addSpace(id, added)) else {
            return .failure(.notWritten)
        }
        settleAddedSpaces([id])
        return .success(())
    }

    /// What Spaces the live profile's file just took owe live.
    func settleAddedSpaces(_ ids: Set<SpaceID>) {
        // A heal seed added is the user's now (#3802).
        retireHealedSpaces(declared: ids)
        syncGuiSpacesToLive()
        updateBars()
    }

    /// Live Space `id` as the live profile takes it: after the last
    /// of `declared` before it in live order, on `pin`, else on its
    /// live pin.
    func addition(
        of id: SpaceID,
        to declared: Set<SpaceID>,
        pin: ScreenSlotKey? = nil
    ) -> AddedSpace {
        addedSpace(
            id,
            after: state.workspaces.allSpaces.map(\.id)
                .prefix { $0 != id }.last { declared.contains($0) },
            pin: pin
                ?? spacePins[id].flatMap {
                    liveScreenOrder.slot(of: ScreenAreaKey(parsing: $0))
                }
        )
    }

    /// Live Space `id` as a profile lists it: its live mode and
    /// icon, after `after`, pinned to `pin`. The New Screen Setup
    /// window's add into a profile not live takes it too (#3802).
    func addedSpace(
        _ id: SpaceID,
        after: SpaceID?,
        pin: ScreenSlotKey?
    ) -> AddedSpace {
        AddedSpace(
            after: after,
            mode: state.workspaces[id]?.mode ?? .bsp,
            pin: pin,
            icon: tiler.settings.spaceIcons[id]
        )
    }

    /// Removes `id` from the live profile's file; the caller
    /// deletes the live Space. A Space the profile does not declare
    /// has nothing to remove.
    func removeFromProfile(
        _ id: SpaceID
    ) -> Result<Void, ProfileScopeRefusal> {
        if let refusal = profileScopeRefusal(of: id) {
            return .failure(refusal)
        }
        guard profiles.active?.declaredSpaces.contains(id) == true else {
            return .success(())
        }
        return writeThroughLiveProfile(.removeSpace(id))
            ? .success(()) : .failure(.notWritten)
    }

    /// Why `profile` scope refuses `id`, naming the other source
    /// that declares it.
    func profileScopeRefusal(of id: SpaceID) -> ProfileScopeRefusal? {
        guard profiles.currentName != nil else { return .noProfile }
        if state.heldSpaces[id] != nil { return .held }
        let other = declaredSources(of: id).first { !$0.hasPrefix("profile:") }
        return other.map { .declaredElsewhere($0) }
    }
}
