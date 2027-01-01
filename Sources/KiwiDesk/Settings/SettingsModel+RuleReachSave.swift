import KiwiDeskCore

/// What a Save's rule half did (#1393).
enum RuleReachWrite: Equatable {
    /// No checklist, or nothing it reaches changed.
    case nothing
    /// Every reached file and the base were written.
    case landed
    /// A write failed; some files may have been written.
    case failed
}

/// A Save's rule half and the edit-target menu (#1393), split
/// from `SettingsModel+RuleReach` at the file ceiling.
extension SettingsModel {
    /// Writes every profile file and the shared rules the draft's
    /// checklist reached, and says what happened — the one answer
    /// every Save door reads, so none infers from its own control
    /// flow which half landed. A stored page's own shortcut
    /// override is left to its Save's diff (`overwriteProfile`),
    /// which carries its layer structure too.
    func saveRuleReach() -> RuleReachWrite {
        var written = RuleReachWrite.nothing
        // The lenses after their chords and marks, ahead of every
        // gui.json write of the Save — on every door (#2103).
        core.withLensReachHeld {
            written = writeRuleReach()
            if written != .failed { saveLensHalf() }
        }
        return written
    }

    /// The snapshot a Save writes, nil when it would write
    /// nothing — the one pick the write and the Starter's Save
    /// (`profileOwnedChanged`, #3759) read. With no page — a
    /// built-in live — `pagelessReach`.
    var pendingReach: RuleReachSnapshot? {
        guard let reach = encodedReach ?? pagelessReach, reach.isEdited
        else { return nil }
        return reach
    }

    /// The layered snapshot with no page: the lens crossings, and the
    /// layers deleted or renamed (#4371). Its shared rows go to
    /// gui.json beside it, so it carries them only where a profile's
    /// file must follow: a copy of one that moved (#4299), one it
    /// leaves out that did (#4312), or a layer's.
    private var pagelessReach: RuleReachSnapshot? {
        guard let layered = layeredReach, target == .live else {
            return layeredReach
        }
        var moved = layered
        moved.encodeSharedKeys(config.layers, opened: cleanConfig.layers)
        return layered.keyLayers.profiles.contains(
            where: moved.keyOverrideMoved
        ) ? moved : layered
    }

    private func writeRuleReach() -> RuleReachWrite {
        guard let reach = pendingReach else { return .nothing }
        return write(reach, keysLeftTo: editingProfile)
    }

    func write(
        _ reach: RuleReachSnapshot,
        keysLeftTo page: String?
    ) -> RuleReachWrite {
        do {
            try core.saveRuleReach(reach, keysLeftTo: page)
            return .landed
        } catch {
            profileWarning = ProfileFailure.savingFailed(
                NewerFormatText.detail(error)
            )
            core.onLog("rule reach save failed: \(error)")
            return .failed
        }
    }

    /// Whether Save as new profile… waits: a checklist choice
    /// reaches past the edited page — the shared base, another
    /// profile, a layer or a lens — which a copy cannot carry, since
    /// it writes the page's values into its own file alone. A plain
    /// value edit, and a pick or removal kept to the page, is the
    /// copy's own (#3785); so is the page following a shared value the
    /// draft leaves as it is (#4448). A rename opens no copy its move
    /// holds.
    var copyWaitsOnReach: Bool {
        let edits = editsPastRejoins
        guard let page = editingProfile else { return !edits.isEmpty }
        return !edits.keepsTo(page)
    }

    /// `storedEdits` less each shared tick that moved the page's own
    /// file alone, on the row's key and on the one a move took it from
    /// (#4441).
    private var editsPastRejoins: RuleReachEdits {
        var edits = storedEdits
        guard let reach = encodedReach, let page = reachProfile else {
            return edits
        }
        func stays(_ row: ReachSubject) -> Bool {
            reach.ground(of: row.family)?.staysWith(row.key, page) == true
        }
        for (family, picks) in edits.reach {
            edits.reach[family] = picks.filter { key, pick in
                let row = ReachSubject(family: family, key: key)
                let origin = reachEdits.origins[row] ?? nil
                return
                    !(pick.reach.isShared && stays(row)
                    && origin.map(stays) != false)
            }
        }
        return edits
    }

    /// Profiles in the order the edit-target menu lists them: the
    /// loaded one first, then those knowing the connected screen
    /// count, then the rest, highest count first, each in saved
    /// order.
    var profileMenuOrder: [String] {
        let loaded = activeProfile
        let connected = displays.count
        let rest = profiles.summaries.filter { $0.name != loaded }
        let ordered = rest.enumerated().sorted { lhs, rhs in
            let lHere = lhs.element.knows(count: connected)
            let rHere = rhs.element.knows(count: connected)
            if lHere != rHere { return lHere }
            let l = lhs.element.shownCount(connected: connected)
            let r = rhs.element.shownCount(connected: connected)
            if l != r { return l > r }
            return lhs.offset < rhs.offset
        }.map(\.element.name)
        return (loaded.map { [$0] } ?? []) + ordered
    }
}
