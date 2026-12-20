import Foundation

/// A built-in layout made a stored profile: a preset's apply and
/// the Starter's seed and restore (#53, #466, #3754).
extension KiwiCore {
    /// Applies a built-in Preset and materializes it as a real,
    /// editable profile named after the preset (`_N`-suffixed
    /// when taken; repeated Applies accumulate copies — #53).
    /// Spaces planned for the main display follow it, unpinned;
    /// secondary-screen spaces pin to the live fingerprints.
    /// Returns the saved profile's name, which a thrown
    /// `ProfileClaimFailed` carries as its claimant (#4089).
    @discardableResult
    public func applyStandard(
        _ layout: StandardLayout
    ) throws -> String {
        try materializeStandard(layout) {
            self.profiles.freeName(
                base: layout.starterTitle?.profileName ?? layout.name
            )
        }
    }

    /// Applies `layout` live and saves it as the profile `name`
    /// answers, asked after the apply; `shaping` edits the built
    /// profile before the save. The one body of a preset's apply
    /// and the Starter's restore (#53, #3754).
    @discardableResult
    func materializeStandard(
        _ layout: StandardLayout,
        as name: () -> String,
        shaping: (inout Profile) -> Void = { _ in }
    ) throws -> String {
        guard let composed = composedOnLive(layout) else {
            throw ProfileSaveError.screenCountMismatch(
                expected: [layout.screenCount],
                live: state.workspaces.allDisplays.count
            )
        }
        // `apply(composed:)` adopts the composed placement, so the
        // pins `buildProfile` captures below are already set
        // — and files the Standard, so if the save below fails,
        // state honestly reflects a transient Standard instead of
        // a stale profile.
        apply(composed: composed, forceRetile: true)
        let name = name()
        // Capture-live: the standard was just adopted onto
        // live above, so live IS what this profile records.
        var saved = buildProfile(
            name: name,
            modes: nil,
            isStarterSetup: layout.name == StarterSetup.name
        )
        shaping(&saved)
        let claim = try landing { try saveProfile(saved) }
        // Saving and adopting a stored profile is its first apply,
        // so owed #1741 and #1752 crossings end here too (#1952).
        adoptAppWide(from: saved)
        adoptSharedLook(from: saved)
        // A preset can define more spaces than the first-run seed
        // authored digit shortcuts for; bind the newcomers
        // additively so ⌃⌥N covers them too (#485).
        topUpDigitShortcuts()
        _ = try claim.get()
        return name
    }
}
