import Foundation

/// The writes that change the shared look (#1752), each landing
/// through the one `landSharedLook`: `gui.json` first, then every
/// following profile's file copy re-stamped and the live screen
/// re-resolved, so no copy and no screen goes stale.
extension KiwiCore {
    /// The live profile's switch: nil for a built-in, which follows.
    /// A save asks `lookReference(saving:)`, since nil is an
    /// unreadable file's answer too.
    var liveLookReference: LookReference? {
        profiles.currentName.flatMap { try? profiles.read(name: $0) }?
            .look
    }

    /// The switch a NEW profile is born with, copied from its
    /// source's: own while no shared look exists, since following
    /// then would make it wear, at the crossing, a look it never
    /// did (`SharedLookWriteTests`).
    func lookReference(forNew source: LookReference?) -> LookReference? {
        sharedLook == nil ? .own : source
    }

    /// The switch a save of `settings` stores under any name but the
    /// loaded profile's: that profile's (#1752). With none that can be
    /// read it follows only where the settings wear the shared look
    /// whole, or its write would land a look no profile chose there
    /// (#4520).
    func lookReference(saving settings: TilingSettings) -> LookReference? {
        if let name = profiles.currentName,
            let source = try? profiles.read(name: name)
        {
            return lookReference(forNew: source.look)
        }
        return sharedLook?.isStamped(on: settings) == true ? nil : .own
    }

    /// The one door a write of a FOLLOWER's settings takes: its
    /// look is the shared one, so that is where the write lands —
    /// otherwise the next apply would paint the old shared look
    /// over it. A Keep, a Save as, a stored-profile Settings Save
    /// (`commitSharedLook`) and the tour's paint reach it; an own
    /// profile's write is its own, and before the crossing there is
    /// no shared look to write — the crossing alone seeds it
    /// (`SharedLookWriteTests`). `repaintsLive` false keeps the live
    /// look as it is: a keep writes values already live, beside
    /// pending ones the files do not hold (#1685).
    func recordLookWrite(of profile: Profile, repaintsLive: Bool = true) {
        guard followsSharedLook(profile), isGuiManaged else { return }
        // An owed motion crossing elects this writer first, or the
        // re-stamp would hand its animations to every follower that
        // ran its own (#2176).
        settleSharedMotion(electing: profile)
        // Still owed means its gui.json write failed: landing this
        // look would hand its motion to every follower unfrozen.
        guard !sharedLookLedger.motionOwed else { return }
        let written = LookBody(of: profile.settings)
        guard written != sharedLook else { return }
        landSharedLook(written, repaintsLive: repaintsLive)
    }

    /// Whether `profile` wears the shared look — the one reading a
    /// look write, the follower list and a change report take.
    func followsSharedLook(_ profile: Profile) -> Bool {
        profile.look == nil && sharedLook != nil
    }

    /// A stored-profile Settings Save's look half (#1752): the
    /// edited profile follows, so the draft's look is the shared
    /// one. Its own step, beside `overwriteProfile`, which writes
    /// the profile file alone.
    public func commitSharedLook(ofProfile name: String) {
        guard let saved = try? profiles.read(name: name) else { return }
        recordLookWrite(of: saved)
    }

    /// Lands `base` as the shared look: `gui.json` first, and only
    /// once that write landed is every follower's file copy
    /// re-stamped — the snapshot an older build or a Lua-owned load
    /// reads, never read while it follows — and the live screen
    /// re-resolved unless `repaintsLive` is false. A failed write
    /// changes nothing.
    @discardableResult
    func landSharedLook(_ base: LookBody, repaintsLive: Bool = true) -> Bool {
        let before = sharedLookLedger
        sharedLookLedger.base = base
        sharedLookLedger.owed = false
        guard persistSharedLook() else {
            sharedLookLedger = before
            return false
        }
        restampFollowers()
        if repaintsLive { reresolveLiveLook() }
        return true
    }

    /// Every follower's file copy made to wear the shared look.
    /// Non-adopting, and a copy already wearing it is not rewritten.
    private func restampFollowers() {
        guard let base = sharedLook else { return }
        for var stored in followingProfiles()
        where !base.isStamped(on: stored.settings) {
            let name = stored.name
            stored.settings = wearingSharedLook(stored.settings)
            do {
                try profiles.write(stored)
            } catch {
                onLog("shared look: \(name) not re-stamped: \(error)")
            }
        }
    }

    /// Whether the live screen wears the shared look: a following
    /// profile or a built-in, in a config the GUI manages.
    var liveWearsSharedLook: Bool {
        isGuiManaged && sharedLook != nil && liveLookReference == nil
    }

    /// The live screen's look re-read where it follows — a
    /// following profile or a built-in — through the look alone,
    /// never a whole-profile re-apply, which would reach a standing
    /// temporary layout (#1179).
    func reresolveLiveLook() {
        guard liveLookReference == nil else { return }
        let worn = wearingSharedLook(tiler.settings)
        guard worn != tiler.settings else { return }
        tiler.settings = worn
        retile(pass: .apply)
    }

    /// Every stored profile that wears the shared look, read from
    /// its file.
    func followingProfiles() -> [Profile] {
        profiles.list().compactMap { try? profiles.read(name: $0) }
            .filter(followsSharedLook)
    }

    /// Writes `gui.json` with the stamp; false where nothing
    /// landed.
    @discardableResult
    func persistSharedLook() -> Bool {
        guard let config = guiConfigStore.load() else {
            onLog("shared look: gui.json unreadable, not saved")
            return false
        }
        do {
            try guiConfigStore.save(config)
            return true
        } catch {
            onLog("shared look: gui.json write failed: \(error)")
            return false
        }
    }
}
