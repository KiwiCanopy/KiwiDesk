import Foundation
import KiwiDeskCore

/// A shortcut row's checklist and trash, told by the row itself: an
/// action can have several (#4302, #4312).
extension SettingsModel {
    /// The checklist of the page's shortcut row `id`; nil for a row
    /// that runs nothing.
    func keyReach(_ id: UUID) -> RuleReachReading? {
        guard let reach = encodedReach, let editing = reachProfile,
            let rows = encodedKeyRows,
            let standing = reach.keyReach.rows[id],
            let row = pageRow(id), let key = row.key
        else { return nil }
        let table = reach.keyLayers
        let order = profileMenuOrder.filter(table.profiles.contains)
        let isShared = standing.written.isShared
        var users: Set<String> = [editing]
        var own: [String: String] = [:]
        var ownIsShared: Set<String> = []
        var leftOut: Set<String> = []
        for profile in table.profiles where profile != editing {
            let held = rows.ofAction(row, for: profile)
            if held.contains(where: { $0.row.value == row.value }) {
                users.insert(profile)
                continue
            }
            let mine = held.filter(\.isOwn)
            if isShared && mine.isEmpty {
                leftOut.insert(profile)
            } else if let other = (mine.isEmpty ? held : mine).first {
                own[profile] = Self.keyValueWords(other.row.value)
                if mine.isEmpty { ownIsShared.insert(profile) }
            }
        }
        var reading = RuleReachReading(
            editing: editing,
            loaded: reachLoaded,
            profiles: order + table.profiles.filter { !order.contains($0) },
            unreadable: reach.unreadable,
            shared: isShared,
            hasShared: !table.sharedValues(key).isEmpty,
            users: standing.isFurther ? [editing] : users,
            own: standing.isFurther ? [:] : own,
            ownIsShared: ownIsShared,
            leftOut: leftOut
        )
        reading.layer = row.layer
        reading.extraKey = standing.isFurther
        // A tick refused or not written yet still reads as picked.
        switch reachEdits.keyPicks[id] {
        case .listed(let members)?:
            reading.shared = false
            reading.users = members.union([editing])
            reading.leftOut = []
        case .shared(let joining)?: reading.joined = joining
        case nil: break
        }
        guard !standing.isFurther else { return reading }
        for profile in table.profiles where profile != editing {
            guard let rival = rows.rival(of: row, for: profile),
                let taker = rival.key
            else { continue }
            reading.takenBy[profile] = keyName(taker, in: table)
            if row.binding.isSequence || rival.binding.isSequence {
                reading.clashing.insert(profile)
            }
        }
        if let evicted = standing.evicted {
            let name = KeybindingCatalog.localizedName(
                of: evicted.row.binding,
                config: config
            )
            for profile in evicted.profiles { reading.evicted[profile] = name }
        }
        if let layer = layerReach(row.layer) {
            reading.lacking = Set(reading.profiles).subtracting(layer.users)
            reading.layerShared = layer.shared
        }
        return reading
    }

    /// The page's row `id`, in its layer.
    private func pageRow(_ id: UUID) -> KeyRow? {
        for layer in config.layers {
            if let row = layer.bindings.first(where: { $0.id == id }) {
                return KeyRow(layer: layer.name, binding: row)
            }
        }
        return nil
    }

    /// Records what the trash of `binding`'s row takes with it. A row
    /// the draft added leaves nothing behind.
    func recordKeyRemoval(_ binding: KeyBinding, _ removal: RuleRemoval) {
        let id = binding.id
        var removal = removal
        var edits = reachEdits
        edits.dropRows([id])
        let standing = encodedReach?.keyReach.rows[id]
        // The draft made the row this page's alone, so nothing asked:
        // the others keep what their files have (#4382).
        let isReleased = reachEdits.releasedKeys.contains(id)
        let alone = RuleReach.listed([reachProfile ?? ""])
        if let standing, standing.written == alone,
            isReleased || standing.standard != alone
        {
            removal = .here
        }
        // An own row leaves this page alone without a word on it, and
        // a further one is nobody else's.
        let isSilent =
            !isReleased
            && (standing?.isFurther == true
                || removal == .here && standing?.standard.isShared == false)
        if wasOpened(id), !isSilent {
            edits.removal[.key, default: [:]][id.uuidString] = removal
        }
        if edits != reachEdits { reachEdits = edits }
    }

    /// Records that the row `id` gave up its key here alone, before it
    /// is written (#4382): Replace took it, whose row then decides for
    /// the other profiles, or × was answered for this profile. A tick
    /// made earlier spoke of the key it had.
    func releaseKey(_ id: UUID) {
        guard reachProfile != nil, wasOpened(id) else { return }
        var edits = reachEdits
        edits.dropRows([id])
        edits.releasedKeys.insert(id)
        reachEdits = edits
    }

    /// Records how far a row's × goes. Everywhere is as far as the row
    /// itself reaches, which needs no word.
    func recordKeyClear(_ id: UUID, _ removal: RuleRemoval) {
        if removal == .here {
            releaseKey(id)
        } else if keyRemovalReach(id) != nil {
            // The answer to a question, not the default of none.
            reachEdits.releasedKeys.remove(id)
        }
    }

    /// Forgets that a row gave up its key, once `binding` is that row
    /// as it was opened: its next change is as shared as the row. Told
    /// by what it runs, since a Built-in row comes back with a new id.
    func forgetRelease(of binding: KeyBinding) {
        guard !reachEdits.releasedKeys.isEmpty,
            let layer = config.layers.first(where: { layer in
                layer.bindings.contains { $0.id == binding.id }
            }),
            let opened = cleanConfig.layers.first(where: {
                $0.name == layer.name
            })
        else { return }
        let back = opened.bindings.filter { $0.sameAction(as: binding) }
        let left = reachEdits.releasedKeys.subtracting(back.map(\.id))
        if left != reachEdits.releasedKeys { reachEdits.releasedKeys = left }
    }

    /// Whether the page was opened with the row `id`.
    private func wasOpened(_ id: UUID) -> Bool {
        cleanConfig.layers.contains { layer in
            layer.bindings.contains { $0.id == id }
        }
    }

    /// The checklist a shortcut's trash asks with, nil where it only
    /// takes the row from this page: nobody else's file has it, whatever
    /// a tick still to be saved says, or the draft added it.
    func keyRemovalReach(_ binding: KeyBinding) -> RuleReachReading? {
        keyRemovalReach(binding.id)
    }

    private func keyRemovalReach(_ id: UUID) -> RuleReachReading? {
        guard offersReachColumn, wasOpened(id),
            let row = keyReach(id), row.users.count > 1,
            let standing = encodedReach?.keyReach.rows[id]
        else { return nil }
        // A released row ticked back is still in the others' files.
        if case .listed(let holders) = standing.standard,
            holders.count < 2, !reachEdits.releasedKeys.contains(id)
        {
            return nil
        }
        return row
    }
}
