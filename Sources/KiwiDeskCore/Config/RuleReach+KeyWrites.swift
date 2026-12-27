import Foundation

/// One action's value as a page or a verb writes it.
public struct KeyWrite: Sendable {
    public var key: String
    public var value: String?
    public var reach: RuleReach
    public var removal: RuleRemoval

    public init(
        key: String,
        value: String?,
        reach: RuleReach,
        removal: RuleRemoval = .everywhere
    ) {
        self.key = key
        self.value = value
        self.reach = reach
        self.removal = removal
    }
}

extension RuleReachTable where Value == String {
    /// `applyKeys` for one write.
    public mutating func applyKey(
        _ key: String,
        value: String?,
        reach: RuleReach,
        removal: RuleRemoval = .everywhere,
        editing: String
    ) {
        applyKeys(
            [KeyWrite(key: key, value: value, reach: reach, removal: removal)],
            editing: editing
        )
    }

    /// `apply` for every write, then each one's takeover: where its
    /// key now holds its value — the base, or a profile — another
    /// action bound to that combo in the same layer loses it, recorded
    /// in the table so the pill and its own row see it. The takeovers
    /// wait until every write is in, or two actions swapping chords
    /// take from a rival what it is about to give up (#4312); of two
    /// writes on one combo the later keeps it.
    public mutating func applyKeys(_ writes: [KeyWrite], editing: String) {
        applyKeys(writes, editing: editing, before: self)
    }

    /// `before` is the table the page was opened on, which a rival's
    /// old combo is read from.
    mutating func applyKeys(
        _ writes: [KeyWrite],
        editing: String,
        before: Self
    ) {
        for write in writes {
            apply(
                write.key,
                value: write.value,
                reach: write.reach,
                removal: write.removal,
                editing: editing
            )
            if write.value == nil, base[write.key] == nil {
                dropSharedExtras(write.key)
            }
        }
        for write in writes.reversed() {
            guard let value = write.value, !value.isEmpty else { continue }
            let ticked: Set<String>
            switch write.reach {
            case .shared(let joining): ticked = joining
            case .listed(let members): ticked = members
            }
            takeOver(
                write.key,
                value: value,
                before: before,
                rivals: rivals(of: write.key),
                ticked: ticked,
                editing: editing,
                chord: Self.chord(of:value:),
                clashes: Self.clashes
            )
        }
    }
}
