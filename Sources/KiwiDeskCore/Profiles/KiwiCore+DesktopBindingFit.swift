import Foundation

/// Why a Desktop binding loads no profile, and the ONE judgement
/// of whether a profile's screen count fits the connected one
/// (#1394): Core decides it, the Desktops rows only narrate it
/// (`DesktopBindingFitSeamTests`).
public enum DesktopBindingRefusal: Error {
    /// A bound profile's file exists and could not be read.
    case unreadable(Error)
    /// No bound profile exists any more: its id names no file, or
    /// a pending name has none (#2324). `names` are the labels.
    case missing(names: [String])
    /// No bound profile is saved for the connected count;
    /// `saved` is each READABLE one with its counts, in binding
    /// order (#1436) — an unreadable sibling is not among them.
    case screenCount(saved: [SavedCount], connected: Int)

    /// One readable bound profile and the counts it knows (#3644).
    public struct SavedCount: Equatable, Sendable {
        public let name: String
        public let counts: Set<Int>
    }
    /// No display reading yet: the first config load runs before
    /// the loop publishes displays, and a paused engine discovers
    /// none. The first monitor change re-judges.
    case displaysUnknown
    /// Every bound profile is scoped to another screen setup than
    /// the connected one (#1609).
    case otherSetups

    /// The count verdict alone, pure; nil where `profileCounts`, the
    /// counts a profile knows (#3644), hold `connected`. A
    /// `.screenCount` from here carries no census — `saved` is
    /// empty, since counts name no profile; the gate fills it over
    /// the binding.
    public static func of(
        profileCounts: Set<Int>,
        connected: Int
    ) -> DesktopBindingRefusal? {
        if connected == 0 { return .displaysUnknown }
        guard profileCounts.contains(connected) else {
            return .screenCount(saved: [], connected: connected)
        }
        return nil
    }

    /// The log line's tail, after the door names itself.
    func narrative(binding: DesktopBinding) -> String {
        let names = binding.names.map { "'\($0)'" }
            .joined(separator: ", ")
        let plural = binding.names.count > 1
        switch self {
        case .missing(let gone):
            return "profile\(gone.count > 1 ? "s" : "") "
                + gone.map { "'\($0)'" }.joined(separator: ", ")
                + " no longer exist\(gone.count > 1 ? "" : "s"); "
                + "the binding stands aside"
        case .unreadable(let error):
            return "cannot load profile\(plural ? "s" : "") "
                + "\(names): \(error)"
        case .screenCount(let saved, let connected):
            let counted =
                saved.count == 1
                ? "profile '\(saved[0].name)' is for "
                    + Profile.spelled(saved[0].counts)
                : "profiles "
                    + saved.map {
                        "'\($0.name)' for "
                            + Profile.spelled($0.counts)
                    }
                    .joined(separator: ", ")
            return
                "\(counted) screen(s), \(connected) connected; "
                + "the binding stands aside"
        case .displaysUnknown:
            return
                "profile\(plural ? "s" : "") \(names) "
                + "wait\(plural ? "" : "s") for the first display "
                + "reading; the binding stands aside"
        case .otherSetups:
            return
                "profile\(plural ? "s" : "") \(names) "
                + "\(plural ? "are" : "is") bound for other screen "
                + "setups; the binding stands aside"
        }
    }
}

/// What a Desktop binding loads: the profile, and the entry that
/// fired it (#1609) — so a reader of the rung asks the pick rather
/// than re-deriving which tier matched.
struct BoundPick {
    let profile: Profile
    let entry: DesktopBinding.Entry
}

/// An id no readable file carries while a profile file too broken
/// to name its id sits in the folder: absence is unproven (#2324).
struct UndeterminedProfile: Error {}

/// A binding whose list is empty — a shape no writer produces,
/// named so the gate can refuse it rather than crash.
struct EmptyDesktopBinding: Error {}

extension KiwiCore {
    /// The profile a Desktop binding loads, or why it does not —
    /// the ONE gate every reader of a binding's profile takes
    /// (#1394, `DesktopBindingFitTests`).
    ///
    /// A binding fires only through a bound profile saved for
    /// the connected screen count (#1436) and scoped to the
    /// connected setup or to all of them (#1609): one scoped to
    /// exactly these screens first, then one for all setups —
    /// within each, the LIVE one where it is listed and fits,
    /// else the first in binding order that does — the one rank
    /// `DesktopBinding.ranked(for:preferring:)` gives, so the
    /// door's stand-down for the live profile is this gate's own
    /// pick. With none, and before the first display reading, it
    /// stands aside and the rungs below it answer. A bound load
    /// therefore always fits by count and by scope.
    func boundProfile(
        of binding: DesktopBinding
    ) -> Result<BoundPick, DesktopBindingRefusal> {
        let connected = state.workspaces.allDisplays.count
        let ranked = binding.ranked(
            for: liveFingerprints,
            preferring: liveProfileRef
        )
        if ranked.isEmpty, !binding.entries.isEmpty {
            if connected == 0 { return .failure(.displaysUnknown) }
            // Bound only for other counts (#3644): the entries'
            // counts are the census, read off the record.
            let here: Set<[String]?> = [
                nil, DesktopBinding.Entry.canonical(liveFingerprints),
            ]
            let counted = binding.entries.filter {
                here.contains($0.setup) && $0.count != nil
            }
            guard !counted.isEmpty else { return .failure(.otherSetups) }
            return .failure(
                .screenCount(
                    saved: counted.map {
                        .init(name: $0.name, counts: [$0.count ?? 0])
                    },
                    connected: connected
                )
            )
        }
        var saved: [DesktopBindingRefusal.SavedCount] = []
        var unreadable: Error?
        var missing: [String] = []
        var waiting = false
        for entry in ranked {
            let name: String
            switch bindingResolution(of: entry) {
            case .profile(let file), .unreadable(let file?): name = file
            case .unreadable(nil):
                unreadable = UndeterminedProfile()
                continue
            case .missing:
                missing.append(entry.name)
                continue
            }
            let profile: Profile
            do {
                profile = try profiles.read(name: name)
            } catch {
                unreadable = error
                continue
            }
            // A file edited in place moves no folder stamp, so the
            // index may name a file that no longer holds the id.
            if let id = entry.id, profile.id != id {
                missing.append(entry.name)
                continue
            }
            switch DesktopBindingRefusal.of(
                profileCounts: profile.screenCounts,
                connected: connected
            ) {
            case nil:
                return .success(BoundPick(profile: profile, entry: entry))
            case .displaysUnknown?:
                waiting = true
            case .screenCount?:
                saved.append(
                    .init(name: name, counts: profile.screenCounts)
                )
            case .unreadable?, .otherSetups?, .missing?:
                break
            }
        }
        if waiting { return .failure(.displaysUnknown) }
        guard saved.isEmpty else {
            return .failure(
                .screenCount(saved: saved, connected: connected)
            )
        }
        if let unreadable { return .failure(.unreadable(unreadable)) }
        guard !missing.isEmpty else {
            return .failure(.unreadable(EmptyDesktopBinding()))
        }
        return .failure(.missing(names: missing))
    }

    /// The entry a bind of `name` files: by the id of the profile
    /// saved under that name, else pending (#2324), unpinned —
    /// `promotePendingBindings` pins it (#3644).
    func bindingEntry(
        named name: String,
        setup: [String]? = nil
    ) -> DesktopBinding.Entry {
        DesktopBinding.Entry(id: pendingID(name), name: name, setup: setup)
    }

    /// Files `bind_profile_to_desktop`'s entries on `binding`: one
    /// per count the profile knows now, or one left unpinned for a
    /// profile not saved yet (#3644); a scoped entry carries its
    /// setup's count.
    func fileBinding(
        of name: String,
        setup: [String]?,
        into binding: inout DesktopBinding
    ) {
        let entry = bindingEntry(named: name, setup: setup)
        let counts = entry.count.map { [$0] } ?? bindingCounts(of: entry)
        for filed in counts?.sorted().map(entry.pinnedToCount) ?? [entry] {
            binding.bind(filed)
        }
    }

    /// The screen counts an entry's profile knows, nil where it has
    /// no readable profile or knows none — what the pin reads
    /// (#3644). A profile that knows no screen reads count 0, which
    /// no entry may be pinned to.
    func bindingCounts(of entry: DesktopBinding.Entry) -> Set<Int>? {
        guard case .profile(let file) = bindingResolution(of: entry),
            let counts = (try? profiles.read(name: file))?.screenCounts
                .filter({ $0 >= 1 }),
            !counts.isEmpty
        else { return nil }
        return counts
    }

    /// The live profile as a binding names it, from adoption state.
    var liveProfileRef: (id: ProfileID, name: String)? {
        guard let id = profiles.currentID,
            let name = profiles.currentName
        else { return nil }
        return (id, name)
    }

    /// Whether the gate would pick the profile ALREADY live —
    /// answered from adoption state, never by reading its file
    /// (#1245, `DesktopBindingPerCountTests` ▸
    /// `liveProfileIsNotReread`): the live profile heads the
    /// gate's own rank for the connected setup (#1609) and fits
    /// the connected count. The binding door's stand-down; false
    /// sends it to `boundProfile(of:)`.
    func bindingPicksLiveProfile(_ binding: DesktopBinding) -> Bool {
        guard let live = liveProfileRef,
            let counts = profiles.currentScreenCounts,
            let first = binding.ranked(
                for: liveFingerprints,
                preferring: live
            ).first,
            DesktopBinding.names(first, live)
        else { return false }
        return DesktopBindingRefusal.of(
            profileCounts: counts,
            connected: state.workspaces.allDisplays.count
        ) == nil
    }
}
