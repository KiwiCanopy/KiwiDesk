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
        reading.evicted = evicted(by: row, isShared, in: table)
        if let layer = layerReach(row.layer) {
            reading.lacking = Set(reading.profiles).subtracting(layer.users)
            reading.layerShared = layer.shared
        }
        return reading
    }

    /// The profiles that lose a shared shortcut to `row`, each with its
    /// name, where this page leaves that one out and so never drew it
    /// (#4382): one shared row holds a chord.
    private func evicted(
        by row: KeyRow,
        _ isShared: Bool,
        in table: KeyRowTable
    ) -> [String: String] {
        guard isShared, let editing = reachProfile,
            let before = layeredReach?.keyLayers,
            let lost = before.shared.first(where: { old in
                old.sharesChord(with: row) && !old.sharesAction(with: row)
                    && !table.shared.contains { $0.id == old.id }
            }), let key = lost.key
        else { return [:] }
        func had(_ profile: String) -> Bool {
            before.rows(for: profile).contains { $0.id == lost.id }
        }
        guard !had(editing) else { return [:] }
        let name = keyName(key, in: before)
        return table.profiles.filter { $0 != editing && had($0) }
            .reduce(into: [:]) { $0[$1] = name }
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
        let alone = RuleReach.listed([reachProfile ?? ""])
        if let standing, standing.written == alone,
            standing.isTaken || standing.standard != alone
        {
            removal = .here
        }
        // An own row leaves this page alone without a word on it, and
        // a further one is nobody else's.
        let isSilent =
            standing?.isFurther == true
            || removal == .here && standing?.standard.isShared == false
                && standing?.isTaken == false
        if wasOpened(id), !isSilent {
            edits.removal[.key, default: [:]][id.uuidString] = removal
        }
        if edits != reachEdits { reachEdits = edits }
    }

    /// Records how far emptying the keys of the row `id` goes, before
    /// the row is written (#4382). One nobody else shares needs no word.
    func recordKeyClear(_ id: UUID, _ removal: RuleRemoval) {
        guard let reading = keyRemovalReach(id) else { return }
        switch removal {
        case .here:
            setReach(.key, id.uuidString, .listed([reading.editing]))
        case .everywhere:
            // A pick of its own, or a row taking the chord later would
            // narrow it (`KeyPageEdit.settleTaken`).
            guard reachEdits.keyPicks[id] == nil,
                let standard = encodedReach?.keyReach.rows[id]?.standard
            else { return }
            setReach(.key, id.uuidString, standard)
        }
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
        if case .listed(let holders) = standing.standard,
            holders.count < 2
        {
            return nil
        }
        return row
    }
}
