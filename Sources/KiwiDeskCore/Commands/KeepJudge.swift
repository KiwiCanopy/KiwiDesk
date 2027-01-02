import Foundation

/// Where a leaf would be kept, why it cannot be, and whether it
/// already is — the one table a report and `keep_settings` read.
struct KeepJudge {
    let guiManaged: Bool
    /// The live profile as stored, read once; nil with none live.
    let profile: Profile?
    /// Whether the live profile wears the shared look.
    let follows: Bool
    let live: JSONValue
    /// The live profile's keep document as stored; nil with none.
    let stored: JSONValue?
    /// The shared values `gui.json` stores, which need no profile;
    /// nil where no rule is judged or `gui.json` owns nothing.
    let storedShared: JSONValue?
    /// The app-wide values `gui.json` holds, read from the file: the
    /// ledger's settled ones may still wait for a failed write.
    let storedAppWide: JSONValue?
    /// A live lens has a fade of its own (#3246).
    let hasLensFade: Bool
    /// A newer build wrote a profile that marks a lens a command
    /// deleted, which a keep of the list would rewrite.
    let lensMarksAreNewer: Bool
    /// The rule families across the files, read once; nil where
    /// `gui.json` does not own them.
    let rules: RuleReachSnapshot?
    let page: String?
    /// The live profile's file is a newer build's, which is why it
    /// reads as none (#2490).
    let profileIsNewer: Bool
    /// A store a shared write lands in is a newer build's, read
    /// before any write so the report and the keep agree (#2490).
    let sidecarIsNewer: Bool
    let liveSettings: TilingSettings
    let liveSpaces: Set<SpaceID>
    /// The values the live profile holds as its own, a command's
    /// included (#4424), by their paths.
    let liveOwn: Set<[String]>
    /// The values the live profile's file holds as its own.
    let storedOwn: Set<[String]>
    /// The app-wide values are in no file yet: a write of one would
    /// end their crossing and replace the live ones (#1741).
    let owesAppWide: Bool
    /// The paths to judge come from a diff or a report, so one neither side
    /// holds is a value set and cleared again. Typed ids prove
    /// nothing: there it names no setting (#4482).
    var pathsAreReported = false

    /// Whether the leaf's live value is the stored one — a removal
    /// that landed included, where neither side holds it any more. An
    /// own value the file only matches by following the shared one is
    /// stored only while that one is: keeping that would move it.
    /// A number beneath a gap that follows the border on both sides
    /// counts as stored, though the two may differ (#4608).
    func holds(_ path: [String]) -> Bool {
        if path.first == KeepRoot.appWide { return holdsAppWide(path) }
        if isBeneathFollowingGap(path) { return true }
        let isShared = Self.isShared(path)
        guard let side = isShared ? storedShared : stored,
            KeepPointer.value(at: path, in: live)
                == KeepPointer.value(at: path, in: side)
        else { return false }
        return isShared || !liveOwn.contains(path)
            || storedOwn.contains(path)
            || holds([KeepRoot.shared] + path)
    }

    func verdict(of path: [String]) -> TouchedLeaf? {
        if Self.isShared(path) { return sharedVerdict(of: path) }
        if path.first == KeepRoot.appWide { return appWideVerdict(of: path) }
        if path.first == KeepRoot.arrangement {
            return arrangementVerdict(of: path)
        }
        let id = KeepPointer.string(path)
        let liveValue = KeepPointer.value(at: path, in: live)
        let storedValue = self.stored.flatMap {
            KeepPointer.value(at: path, in: $0)
        }
        func leaf(_ owner: KeepOwner, _ refusal: NotKeepable? = nil)
            -> TouchedLeaf
        {
            let refusal = refusal ?? latch(of: owner)
            return TouchedLeaf(
                id: id,
                owner: owner,
                notKeepable: refusal,
                stored: refusal == nil && holds(path),
                value: liveValue,
                effect: liveSettings.effect(at: path)
            )
        }
        let rest = Array(path.dropFirst())
        let known: Bool
        switch path.first {
        case KeepRoot.settings?: known = !rest.isEmpty
        case KeepRoot.spaceModes?: known = rest.count == 1
        default: known = KeepFamily.leaf(at: path) != nil
        }
        guard known else { return leaf(.none, .unknown) }
        guard guiManaged else { return leaf(.initLua, .luaOwned) }
        guard let declared = profile?.declaredSpaces, stored != nil else {
            return leaf(.none, profileIsNewer ? .newerFormat : .noProfile)
        }
        // A path neither side holds names no setting, but for one the
        // profile turned off.
        if liveValue == nil, storedValue == nil, !liveOwn.contains(path),
            !pathsAreReported
        {
            return leaf(.none, .unknown)
        }
        if path.first == KeepRoot.spaceModes {
            // With no live value the Space is gone, and nothing is left.
            return liveValue == nil || declared.contains(SpaceID(rest[0]))
                ? leaf(.profile) : leaf(.none, .temporarySpace)
        }
        if path.first == KeepRoot.appRules
            || path.first == KeepRoot.titledAppRules
        {
            if let space = liveValue?.stringValue,
                !declared.contains(SpaceID(space))
            {
                return leaf(.none, .temporarySpace)
            }
        }
        if KeepFamily.leaf(at: path) != nil {
            guard let shared = isKeptShared(path) else {
                return leaf(.none, .notWritten)
            }
            return leaf(shared ? .sharedRules : .profile)
        }
        if namesTemporarySpace(rest, declared: declared) {
            return leaf(.none, .temporarySpace)
        }
        return Self.isLookLeaf(rest) && follows
            ? leaf(.sharedLook) : leaf(.profile)
    }

    /// Whether a settings leaf is keyed by a live Space the profile
    /// does not declare — asked of `TilingSettings.removeSpace`,
    /// the one list of what a Space owns there, so a new Space-keyed
    /// map needs no entry here.
    private func namesTemporarySpace(
        _ path: [String],
        declared: Set<SpaceID>
    ) -> Bool {
        let candidates = path.map { SpaceID($0) }.filter {
            liveSpaces.contains($0) && !declared.contains($0)
        }
        guard !candidates.isEmpty else { return false }
        let value = liveSettings.keepJSON.flatMap {
            KeepPointer.value(at: path, in: $0)
        }
        return candidates.contains { space in
            var without = liveSettings
            without.removeSpace(space)
            return without.keepJSON.flatMap {
                KeepPointer.value(at: path, in: $0)
            } != value
        }
    }
}
