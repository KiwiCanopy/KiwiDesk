import Foundation

/// `set_reach /lenses/<name>` (#4542 ▸ Ruling): a KiwiVision lens's
/// "Applies to". A lens is app-wide, so unlike a row it needs no live
/// profile, the list may leave that one out, and the write reads no
/// running value back.
extension KiwiCore {
    /// The word that leaves out every profile saved now.
    private static let noReach = "none"

    func setLensReach(
        _ id: String,
        lens name: String,
        _ words: [String]
    ) -> CommandResponse {
        guard let lenses = kiwiVisionLensesInGuiJSON else {
            return .fail("init.lua owns the settings; edit it instead")
        }
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        do { try refuseNewerFiles() } catch {
            return .fail("reach not saved: \(error)")
        }
        // A mark for a name gui.json lacks would meet a later lens.
        guard lenses.contains(where: { Self.names($0, name) }) else {
            return .fail(
                appWide.visionLenses.contains { Self.names($0, name) }
                    ? "\(name) is not saved; keep it with keep_settings first"
                    : "unknown lens: \(name)"
            )
        }
        guard let stored = ruleReachSnapshot() else {
            return .fail("gui.json does not read; nothing was changed")
        }
        let reached: Set<String>
        switch Self.lensReach(words, among: stored.lensProfiles) {
        case .failure(let refusal): return .fail(refusal.reason)
        case .success(let profiles): reached = profiles
        }
        var snapshot = stored
        snapshot.setLensReach(name, reached: reached)
        do { try saveRuleReach(snapshot, origin: .outside) } catch {
            return .fail("reach not saved: \(error)")
        }
        return Self.reached(
            id,
            ReachStanding(
                isShared: reached.count == stored.lensProfiles.count,
                users: stored.lensProfiles.filter(reached.contains),
                differing: []
            ),
            changed: Self.profilesReached(by: snapshot, from: stored)
        )
    }

    /// The saved profiles the words after the id name.
    private static func lensReach(
        _ words: [String],
        among known: [String]
    ) -> Result<Set<String>, ShortcutRefusal> {
        func refuse(_ reason: String) -> Result<Set<String>, ShortcutRefusal> {
            .failure(ShortcutRefusal(reason: reason))
        }
        guard !known.isEmpty else { return refuse("no profile is saved") }
        guard let first = words.first, [sharedReach, noReach].contains(first)
        else {
            let names = Set(words)
            if let other = names.subtracting(known).sorted().first {
                return refuse("unknown profile: \(other)")
            }
            return .success(names)
        }
        guard !known.contains(first) else {
            return refuse(
                "a profile is named \(first); rename it, or name another "
                    + "profile first"
            )
        }
        guard words.count == 1 else {
            return refuse(
                "a lens has no value of a profile's own; name the "
                    + "profiles, or \(first) alone"
            )
        }
        return .success(first == sharedReach ? Set(known) : [])
    }

    private static func names(_ lens: VisionLens, _ name: String) -> Bool {
        AppWideSettings.sameLens(lens.name, name)
    }
}
