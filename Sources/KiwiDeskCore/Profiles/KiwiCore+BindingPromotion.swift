import Foundation

/// Pending Desktop bindings — a name bound before any profile
/// carried it, or one stored before ids existed — given the id of
/// the profile they name, once it exists (#2324 ruling 11). The
/// gate resolves a pending entry by name meanwhile, so this only
/// makes the stored map follow a later rename. The same pass sets
/// an id entry's label to its profile's current name, so a rename
/// made on another Mac reaches every row and readout here, and pins
/// every unpinned entry to the counts its profile knows then — the
/// one pin (#3644 ▸ roadmap ruling 2): a binding stored before
/// counts stays on the count its profile had at the upgrade.
extension KiwiCore {
    /// Promotes and pins the runtime map in place — a Lua line's
    /// entries included — and every entry of the stored bindings
    /// where the GUI manages them. Runs at a config load and after
    /// every profile write (`ProfileManager.onProfileWritten`).
    func promotePendingBindings() {
        // The runtime map promotes in place, so an entry it holds
        // beside the stored one keeps its record.
        for key in desktopBindings.keys {
            desktopBindings[key]?.promote(
                pendingID,
                counts: bindingCounts(of:)
            )
            desktopBindings[key]?.refreshLabels(currentLabel)
        }
        guard isGuiManaged else { return }
        var map = guiConfigStore.bindingsFile.load().profileBindings
        var changed = false
        for key in map.keys {
            if map[key]?.promote(
                pendingID,
                counts: bindingCounts(of:)
            ) == true {
                changed = true
            }
            if map[key]?.refreshLabels(currentLabel) == true {
                changed = true
            }
        }
        guard changed else { return }
        do {
            try guiConfigStore.saveBindings(map)
        } catch {
            onLog("desktop bindings: promotion write failed: \(error)")
        }
    }

    /// The file name of an id's readable profile, from the index —
    /// no file is read.
    private func currentLabel(_ id: ProfileID) -> String? {
        guard let holder = profiles.holder(of: id), holder.readable
        else { return nil }
        return holder.file
    }

    // MARK: - Counts (#3644)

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
        for count in counts?.sorted() ?? [] {
            binding.bind(
                DesktopBinding.Entry(
                    id: entry.id,
                    name: name,
                    setup: setup,
                    count: count
                )
            )
        }
        if counts == nil { binding.bind(entry) }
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

    /// The bound profiles' counts for a refusal where every entry
    /// for these screens is bound for another count: by the name
    /// each entry resolves to, else its label, in binding order.
    func otherCountCensus(
        _ binding: DesktopBinding,
        here: Set<[String]?>
    ) -> [DesktopBindingRefusal.SavedCount] {
        var order: [String] = []
        var counts: [String: Set<Int>] = [:]
        for entry in binding.entries where here.contains(entry.setup) {
            guard let count = entry.count else { continue }
            var name = entry.name
            if case .profile(let file) = bindingResolution(of: entry) {
                name = file
            }
            if counts[name] == nil { order.append(name) }
            counts[name, default: []].insert(count)
        }
        return order.map { .init(name: $0, counts: counts[$0] ?? []) }
    }
}
