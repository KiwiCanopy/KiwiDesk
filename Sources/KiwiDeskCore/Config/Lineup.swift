import Foundation

/// A named choice of one Space for each area it names, under one
/// screen count (#3821 rulings 1, 16): stored as
/// `{name, icon, count, spaces: {"1": …, "2#1": …}, focus: "2#1"}`,
/// the count once. Every cell is at `count`, a Space takes at most
/// one and `focus` names one or none, so no value of this type
/// breaks any of these; a writer keeps them through the mutators
/// below.
public struct Lineup: Equatable, Sendable {
    /// The id, as a Space's name is (ruling 4): required, unique in
    /// its list, case-sensitive.
    public var name: String
    /// An SF Symbol name, optional.
    public var icon: String?
    /// The screen count every cell belongs to.
    public let count: Int
    /// Each cell's Space, keyed by the full slot at `count`.
    public private(set) var cells: [ScreenSlotKey: SpaceID]
    /// The cell whose area takes the focus when the lineup shows
    /// (ruling 23), always one of `cells`; nil for "Current area".
    public private(set) var focus: ScreenSlotKey?

    /// Nil where `problem(…)` names one.
    public init?(
        name: String,
        icon: String? = nil,
        count: Int,
        cells: [ScreenSlotKey: SpaceID],
        focus: ScreenSlotKey? = nil
    ) {
        guard
            Self.problem(
                name: name,
                count: count,
                cells: cells,
                focus: focus
            ) == nil
        else { return nil }
        self.name = name
        self.icon = icon
        self.count = count
        self.cells = cells
        self.focus = focus
    }

    /// Why these parts make no lineup, in English for Lua and the
    /// CLI; nil where they do.
    public static func problem(
        name: String,
        count: Int,
        cells: [ScreenSlotKey: SpaceID],
        focus: ScreenSlotKey?
    ) -> String? {
        if name.isEmpty { return "expected a lineup name" }
        if count < 1 { return "expected a screen count of at least 1" }
        let sorted = cells.sorted { $0.key < $1.key }
        if let other = sorted.first(where: { $0.key.count != count }) {
            return "a lineup takes one screen count: \(other.key) "
                + "is not at \(count)"
        }
        var seen: [SpaceID: ScreenSlotKey] = [:]
        for (slot, space) in sorted {
            if let first = seen[space] {
                return "a Space takes one cell: \(space.raw) is in "
                    + "\(first) and \(slot)"
            }
            seen[space] = slot
        }
        if let focus, cells[focus] == nil {
            return "the focus takes one of the lineup's cells: "
                + "\(focus) is none"
        }
        return nil
    }

    /// The cell `space` takes, if any.
    public func cell(of space: SpaceID) -> ScreenSlotKey? {
        cells.first { $0.value == space }?.key
    }

    /// Gives `slot` to `space`, or empties it for nil (ruling 8). A
    /// Space already in another cell moves, so it keeps one; a focus
    /// on the cell it leaves goes with it. False, changing nothing,
    /// for a slot at another count.
    @discardableResult
    public mutating func setCell(
        _ slot: ScreenSlotKey,
        to space: SpaceID?
    ) -> Bool {
        guard slot.count == count else { return false }
        guard let space else {
            drop(slot)
            return true
        }
        if let held = cell(of: space), held != slot { drop(held) }
        cells[slot] = space
        return true
    }

    /// Puts the focus on `slot`, one of the cells, or takes it back
    /// to "Current area" for nil (ruling 23). False, changing
    /// nothing, for a slot that is no cell.
    @discardableResult
    public mutating func setFocus(_ slot: ScreenSlotKey?) -> Bool {
        if let slot, cells[slot] == nil { return false }
        focus = slot
        return true
    }

    /// A Space rename (ruling 4): `from`'s cell names `to`. Where
    /// `to` already takes a cell, `from`'s leaves, so a Space keeps
    /// one cell.
    public mutating func renameSpace(from: SpaceID, to: SpaceID) {
        guard from != to, let slot = cell(of: from) else { return }
        if cell(of: to) == nil { cells[slot] = to } else { drop(slot) }
    }

    /// A Space deletion (ruling 4): its cell leaves.
    public mutating func removeSpace(_ space: SpaceID) {
        if let slot = cell(of: space) { drop(slot) }
    }

    /// Every cell's Space as `to` names it now, all at once so two
    /// may swap; nil drops the cell.
    mutating func mapSpaces(_ to: (SpaceID) -> SpaceID?) {
        var seen: Set<SpaceID> = []
        for (slot, space) in cells.sorted(by: { $0.key < $1.key }) {
            if let new = to(space), seen.insert(new).inserted {
                cells[slot] = new
            } else {
                drop(slot)
            }
        }
    }

    /// This draft of `base` over `live`, part by part under the
    /// draft's name: an icon, a cell or a focus the draft left as
    /// `base` held it takes live's, and a Space the draft put
    /// elsewhere keeps that one cell.
    func rebased(from base: Lineup, onto live: Lineup) -> Lineup {
        var (base, live) = (base, live)
        (base.name, live.name) = (name, name)
        if self == base { return live }
        guard base.count == count, live.count == count else { return self }
        var result = self
        if icon == base.icon { result.icon = live.icon }
        let follows = Set(base.cells.keys).union(live.cells.keys).filter {
            cells[$0] == base.cells[$0]
        }
        for slot in follows { result.cells[slot] = nil }
        for slot in follows.sorted() {
            guard let space = live.cells[slot],
                result.cell(of: space) == nil
            else { continue }
            result.cells[slot] = space
        }
        let wanted = focus == base.focus ? live.focus : focus
        result.focus = wanted.flatMap { result.cells[$0] == nil ? nil : $0 }
        return result
    }

    /// Each cell moves to the slot `live` says its Space lays out in
    /// (#4234). A Space already in its cell comes first; one whose
    /// slot another took keeps its own cell where that is free, else
    /// takes a vacated one, so none is lost.
    mutating func followSpaces(_ live: (SpaceID) -> ScreenSlotKey?) {
        let old = cells.sorted { $0.key < $1.key }
        let slots = old.map { live($0.value) }
        guard zip(old, slots).contains(where: { $1 != nil && $1 != $0.key })
        else { return }
        var new: [ScreenSlotKey: SpaceID] = [:]
        for (cell, slot) in zip(old, slots) where slot == cell.key {
            new[cell.key] = cell.value
        }
        var left: [(key: ScreenSlotKey, value: SpaceID)] = []
        for (cell, slot) in zip(old, slots) where slot != cell.key {
            if let slot, slot.count == count, new[slot] == nil {
                new[slot] = cell.value
            } else {
                left.append(cell)
            }
        }
        for cell in left {
            let free =
                new[cell.key] == nil
                ? cell.key : old.map(\.key).first { new[$0] == nil }
            if let free { new[free] = cell.value }
        }
        let focused = focus.flatMap { cells[$0] }
        cells = new
        focus = focused.flatMap { cell(of: $0) }
    }

    /// The lineup with the cells `keep` accepts alone.
    func keepingCells(where keep: (ScreenSlotKey, SpaceID) -> Bool) -> Lineup {
        var copy = self
        for (slot, space) in cells where !keep(slot, space) {
            copy.drop(slot)
        }
        return copy
    }

    /// A cell leaves, and a focus on it with it: the focus never
    /// passes to another cell (ruling 23).
    private mutating func drop(_ slot: ScreenSlotKey) {
        cells[slot] = nil
        if focus == slot { focus = nil }
    }

    /// Puts back the cell `other`, this lineup's earlier copy, held
    /// for `space`, where neither it nor the cell is taken, and the
    /// focus `other` had on it where none is set since: the inverse
    /// of `removeSpace` (#792).
    public mutating func restoreSpace(_ space: SpaceID, from other: Lineup) {
        guard other.count == count, cell(of: space) == nil,
            let slot = other.cell(of: space), cells[slot] == nil
        else { return }
        cells[slot] = space
        if focus == nil, other.focus == slot { focus = slot }
    }

    /// An area merge (ruling 17): the vanished area's cell moves to
    /// the survivor; where both hold one, the first (left or top)
    /// area's stays and the other Space leaves. A focus on the
    /// vanished area moves with it (ruling 23).
    public mutating func apply(_ remap: ScreenAreaRemap) {
        guard let moved = cells.removeValue(forKey: remap.vanished)
        else { return }
        if cells[remap.survivor] == nil || remap.vanishedLeads {
            cells[remap.survivor] = moved
        }
        if focus == remap.vanished { focus = remap.survivor }
    }
}

extension Lineup: Codable {
    enum CodingKeys: String, CodingKey {
        case name
        case icon
        case count
        case spaces
        case focus
    }

    /// Strict, as every stored decoder (AGENTS.md §5): a cell not
    /// `N` or `N#id` at `count`, a Space in two cells, or a focus
    /// on no cell refuses.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let name = try container.decode(String.self, forKey: .name)
        let icon = try container.decodeIfPresent(String.self, forKey: .icon)
        let count = try container.decode(Int.self, forKey: .count)
        let raw = try container.decode(
            [String: SpaceID].self,
            forKey: .spaces
        )
        func slot(
            _ key: String,
            for field: CodingKeys
        ) throws -> ScreenSlotKey {
            guard let typed = ScreenSlotKey.typed(key),
                let slot = ScreenSlotKey(
                    count: max(count, 1),
                    number: typed.number,
                    areaID: typed.areaID
                )
            else {
                throw DecodingError.dataCorruptedError(
                    forKey: field,
                    in: container,
                    debugDescription: "not a cell at \(count): \(key)"
                )
            }
            return slot
        }
        var cells: [ScreenSlotKey: SpaceID] = [:]
        for (key, space) in raw {
            cells[try slot(key, for: .spaces)] = space
        }
        let focus = try container.decodeIfPresent(String.self, forKey: .focus)
            .map { try slot($0, for: .focus) }
        if let problem = Self.problem(
            name: name,
            count: count,
            cells: cells,
            focus: focus
        ) {
            let cellsHold =
                Self.problem(
                    name: name,
                    count: count,
                    cells: cells,
                    focus: nil
                ) == nil
            throw DecodingError.dataCorruptedError(
                forKey: cellsHold ? .focus : .spaces,
                in: container,
                debugDescription: problem
            )
        }
        self.name = name
        self.icon = icon
        self.count = count
        self.cells = cells
        self.focus = focus
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(icon, forKey: .icon)
        try container.encode(count, forKey: .count)
        var raw: [String: SpaceID] = [:]
        for (slot, space) in cells { raw[Self.stored(slot)] = space }
        try container.encode(raw, forKey: .spaces)
        try container.encodeIfPresent(
            focus.map(Self.stored),
            forKey: .focus
        )
    }

    /// A slot as stored under `count`: `N` or `N#id`.
    private static func stored(_ slot: ScreenSlotKey) -> String {
        ScreenSlotKey.typedSpelling(slot.number, areaID: slot.areaID)
    }
}
