import Foundation

/// A page of shortcuts, now and as it was opened.
public struct KeyPageDraft: Equatable, Sendable {
    public var profile: String
    /// Whether the profile is the loaded one, whose new row every
    /// profile gets.
    public var isLoaded: Bool
    public var layers: [KeyLayer]
    /// The page as it was opened, with the ids its rows still have.
    public var opened: [KeyLayer]
    /// How far a row on the page reaches, by its id; nil at its
    /// default.
    public var picks: [UUID: RuleReach]
    /// How far a row that left the page goes, by the id it had.
    public var removals: [UUID: RuleRemoval]
    /// The rows whose key this page alone gave up, by the ids they had
    /// (#4382): another row took it, or it was cleared here.
    public var released: Set<UUID>
    /// What the page renamed and whom that reaches (#4441). No default:
    /// a rename left out would reach every profile.
    public var renames: RenameReach

    public init(
        profile: String,
        isLoaded: Bool,
        layers: [KeyLayer],
        opened: [KeyLayer],
        picks: [UUID: RuleReach] = [:],
        removals: [UUID: RuleRemoval] = [:],
        released: Set<UUID> = [],
        renames: RenameReach
    ) {
        self.profile = profile
        self.isLoaded = isLoaded
        self.layers = layers
        self.opened = opened
        self.picks = picks
        self.removals = removals
        self.released = released
        self.renames = renames
    }
}

extension KeyPageDraft {
    mutating func add(_ row: KeyBinding, to layer: String) {
        guard let at = layers.firstIndex(where: { $0.name == layer }) else {
            return
        }
        layers[at].bindings.append(row)
    }

    /// Takes the row off the page and out of every profile that has it.
    mutating func remove(_ id: UUID) {
        for at in layers.indices {
            layers[at].bindings.removeAll { $0.id == id }
        }
        removals[id] = .everywhere
    }

    /// `row` in the place of the one `id` names, or added.
    mutating func replace(
        _ id: UUID,
        with row: KeyBinding,
        in layer: String
    ) {
        var row = row
        row.id = id
        for at in layers.indices {
            if let place = layers[at].bindings.firstIndex(where: {
                $0.id == id
            }) {
                layers[at].bindings[place] = row
                return
            }
        }
        add(row, to: layer)
    }
}

/// Which row of the files each row of a page stands for (#4312). The
/// files and the page share no id, so this matches by content, once,
/// on the page as it was opened; every edit after that is told by id.
struct KeyPageLink {
    /// A page row and the row it stands for, nil for an added one.
    struct Row {
        var row: KeyRow
        /// The row as it reads without the draft's renames, which is what
        /// a question about the page's own files compares (#4441).
        var asked: KeyRow
        var ref: KeyRowRef?
        /// The shared row an own one repeats in the profile's words.
        var copyOf: UUID?
        /// The row as the page was opened with it.
        var opened: KeyBinding?

        var sharedID: UUID? {
            if case .shared(let id)? = ref { return id }
            return copyOf
        }
    }

    /// A row the page was opened with and no longer has.
    struct Gone {
        var row: KeyRow
        var ref: KeyRowRef
        var copyOf: UUID?
        /// The page's own id for it.
        var openedID: UUID?

        var sharedID: UUID? {
            if case .shared(let id) = ref { return id }
            return copyOf
        }
    }

    private(set) var rows: [Row] = []
    private(set) var gone: [Gone] = []

    /// `files` is the page's profile as its files hold it, `table` the
    /// same files with the draft's layer edits laid over them, which
    /// keep every row's id.
    init(_ page: KeyPageDraft, files: [KeyLayer], table: KeyRowTable) {
        let stored = Self.pairs(KeyRowTable.rows(page.opened), files)
        let opened = page.opened.flatMap(\.bindings)
            .reduce(into: [UUID: KeyBinding]()) { $0[$1.id] = $1 }
        var used: Set<UUID> = []
        for row in KeyRowTable.rows(page.layers) {
            let asked = KeyRow(
                layer: row.layer,
                binding: page.renames.record.unrenamed(row.binding)
            )
            var linked = Row(row: row, asked: asked, opened: opened[row.id])
            // A layer the draft gave a profile was laid into the files
            // from the page, ids and all.
            let ref =
                stored[row.id].flatMap {
                    table.ref($0, for: page.profile)
                } ?? table.ref(row.id, for: page.profile)
            // One page row each: an outside write can put a second one
            // on the row an edited one stands for.
            if let ref, used.isDisjoint(with: Self.ids(ref, nil)) {
                linked.ref = ref
                linked.copyOf = table.copied(by: ref)
                used.formUnion(Self.ids(ref, linked.copyOf))
            }
            rows.append(linked)
        }
        var left = table.held(by: page.profile).filter {
            !used.contains($0.row.id)
        }.map(\.row)
        for at in rows.indices where rows[at].ref == nil {
            // A new row equal to one that left, or to one this profile
            // leaves out, is that row again, its own spelling first.
            let row = rows[at].asked
            let free = left + table.shared.filter { !used.contains($0.id) }
            let again =
                free.first { $0.isWritten(as: row) }
                ?? free.first { $0.runsAs(row) }
            guard let again,
                let ref = table.ref(again.id, for: page.profile)
            else { continue }
            rows[at].ref = ref
            rows[at].copyOf = table.copied(by: ref)
            used.formUnion(Self.ids(ref, rows[at].copyOf))
            left.removeAll { $0.id == again.id }
        }
        let openedIDs = Dictionary(
            stored.map { ($0.value, $0.key) },
            uniquingKeysWith: { first, _ in first }
        )
        gone = left.compactMap { row in
            table.ref(row.id, for: page.profile).map {
                Gone(
                    row: row,
                    ref: $0,
                    copyOf: table.copied(by: $0),
                    openedID: openedIDs[row.id]
                )
            }
        }
    }

    /// Each opened row's id with the id its files' row has.
    private static func pairs(_ opened: [KeyRow], _ files: [KeyLayer])
        -> [UUID: UUID]
    {
        var free = KeyRowTable.rows(files)
        var result: [UUID: UUID] = [:]
        for row in opened {
            guard let at = free.firstIndex(where: { $0.isWritten(as: row) })
            else { continue }
            result[row.id] = free.remove(at: at).id
        }
        return result
    }

    private static func ids(_ ref: KeyRowRef, _ copy: UUID?) -> [UUID] {
        switch ref {
        case .shared(let id): [id]
        case .own(_, let id): [id] + (copy.map { [$0] } ?? [])
        }
    }
}

extension KeyRowTable {
    /// The shared row a profile's own one repeats in its own words.
    func copied(by ref: KeyRowRef) -> UUID? {
        guard case .own(let profile, _) = ref, let mine = row(ref) else {
            return nil
        }
        return shared.first {
            $0.isWritten(as: mine) && marks[profile]?.contains($0.id) != true
        }?.id
    }
}
