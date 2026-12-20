import Foundation

/// The tour's "Start with" choice (#3294, owner rulings 2026-11-13):
/// what the live desk is to the Spaces step, and the Continue that
/// makes a pick live. Saved on Continue, never on a click.
extension KiwiCore {
    /// A preset copy this tour presentation saved, as written: the
    /// one profile a later pick may delete, and only while its file
    /// still reads exactly so — nothing of the user's is in it.
    public struct TourCopy: Equatable, Sendable {
        let layout: String
        let profile: Profile
    }

    /// What the live desk is to the Spaces step.
    public enum TourDesk: Equatable, Sendable {
        /// The offered layout the desk still is, untouched.
        case untouched(StandardLayout)
        /// No saved profile is live, so a pick starts a profile of
        /// its own and replaces nothing.
        case unsaved
        /// The user's own Spaces, which a pick replaces in place.
        case changed
        /// The user's own profile, live for screens it keeps no
        /// layout for: a replace could not record where its Spaces
        /// go, so a pick, once confirmed, starts a preset copy and
        /// leaves that profile as saved.
        case foreign
    }

    /// Reads the desk against `offered`. A preset counts as
    /// untouched only as `copy`, the copy this presentation saved;
    /// the starter as the starter profile on its own arrangement.
    public func tourDesk(
        among offered: [StandardLayout],
        copy: TourCopy?
    ) -> TourDesk {
        guard let name = profiles.currentName else { return .unsaved }
        // A live profile that cannot be read is still the user's.
        guard let profile = try? profiles.read(name: name) else {
            return .changed
        }
        guard keepsLiveScreens(profile) else { return .foreign }
        if let copy, copy.profile == profile,
            let layout = offered.first(where: { $0.name == copy.layout })
        {
            return .untouched(layout)
        }
        let live = profile.spaceSet(count: liveScreenOrder.count)
        if profile.isStarterSetup,
            let starter = offered.first(where: { $0.starterTitle != nil }),
            let planned = spaceSet(for: starter),
            Self.sameArrangement(planned, live)
        {
            return .untouched(starter)
        }
        return .changed
    }

    /// The Continue where nothing of the user's is replaced:
    /// `layout` becomes live — the starter's own profile where it
    /// is the starter, else a fresh preset copy, returned — and
    /// `copy`, the untouched copy it replaces, is deleted, so copies
    /// never pile up.
    @discardableResult
    public func startTour(
        with layout: StandardLayout,
        replacing copy: TourCopy?
    ) throws -> TourCopy? {
        // Judged before the pick's own save, whose claim of the
        // screens rewrites the copy's file: deleted only while it
        // reads as this tour saved it, so an edit or a binding since
        // makes it the user's.
        let left = copy.flatMap { copy in
            tourCopyIntact(copy) ? copy.profile.name : nil
        }
        var made: TourCopy?
        if layout.starterTitle != nil, let starter = starterProfileName() {
            do {
                try loadProfile(named: starter)
            } catch let claim as ProfileClaimFailed {
                // The starter loaded, so the tour started (#4089).
                onLog("tour: \(claim)")
            }
        } else {
            let name: String
            do {
                name = try applyStandard(layout)
            } catch let claim as ProfileClaimFailed {
                onLog("tour: \(claim)")
                name = claim.claimant
            }
            made = (try? profiles.read(name: name)).map {
                TourCopy(layout: layout.name, profile: $0)
            }
        }
        if let left, left != profiles.currentName {
            let deleted = execute("delete_profile", args: [.string(left)])
            if !deleted.isSuccess {
                onLog(
                    "tour: the replaced copy \(left) stays: "
                        + (deleted.error ?? deleted.status)
                )
            }
        }
        return made
    }

    /// Whether `copy`'s file still reads as this tour saved it.
    public func tourCopyIntact(_ copy: TourCopy) -> Bool {
        (try? profiles.read(name: copy.profile.name)) == copy.profile
    }

    /// `copy` re-read after the tour's own later steps wrote the
    /// live profile (the look, the bars); the caller asks
    /// `tourCopyIntact` before that write, so nothing of the user's
    /// is taken in. Nil where it is no longer live or readable.
    public func tourCopyRead(_ copy: TourCopy) -> TourCopy? {
        guard profiles.currentName == copy.profile.name,
            let profile = try? profiles.read(name: copy.profile.name)
        else { return nil }
        return TourCopy(layout: copy.layout, profile: profile)
    }

    /// The saved starter profile for the connected screen count.
    func starterProfileName() -> String? {
        let count = liveFingerprints.count
        return profiles.allProfiles().first {
            $0.isStarterSetup && $0.knows(count: count)
        }?.name
    }

    /// Two arrangements alike on screen: Spaces in order, each one's
    /// layout (`bsp` where unstated) and the pins at the screen count
    /// they were laid out at.
    static func sameArrangement(_ lhs: SpaceSet, _ rhs: SpaceSet) -> Bool {
        let modes = { (set: SpaceSet) in
            set.spaces.map { set.spaceModes[$0] ?? .bsp }
        }
        return lhs.spaces == rhs.spaces && modes(lhs) == modes(rhs)
            && lhs.count == rhs.count
            && lhs.pins.view(count: lhs.count)
                == rhs.pins.view(count: rhs.count)
    }
}
