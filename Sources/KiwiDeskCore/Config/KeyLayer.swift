import Foundation

/// Keybinding layer model representing shortcuts and optional bar icon.
public struct KeyLayer: Codable, Equatable, Sendable,
    Identifiable
{
    public var name: String
    /// SF Symbol name or emoji icon. Nil for default layer.
    public var icon: String?
    public var bindings: [KeyBinding]

    public var id: String { name }

    public init(
        name: String,
        icon: String? = nil,
        bindings: [KeyBinding] = []
    ) {
        self.name = name
        self.icon = icon
        self.bindings = bindings
    }

    /// The default keybinding layer (`default`).
    public static let defaultLayer = KeyLayer(
        name: KeyLayer.defaultName
    )
    public static let defaultName = "default"

    public var isDefault: Bool { name == Self.defaultName }
}

/// Shortcut row binding a key combo to a Lua action string.
public struct KeyBinding: Codable, Equatable, Sendable,
    Identifiable
{
    /// Authoring category for display in settings UI.
    public enum Kind: String, Codable, Sendable {
        case navigation
        case application
        case custom
        /// A leader chord whose `steps` pick what runs (#1871);
        /// runs nothing on its own press.
        case sequence
    }

    public var id = UUID()
    /// Key combo string (`"alt+h"`); empty while unrecorded.
    public var combo: String
    /// Lua action executed on key trigger.
    public var lua: String
    public var kind: Kind
    /// Row label shown in the editor (nav name / app name).
    public var label: String
    /// What the binding does, in the user's words, shown in place of
    /// its Lua (#2544); empty for none.
    public var desc: String
    /// The group it is listed in: a built-in group's token
    /// (`ShortcutGroup`) or a name that makes a group of its own
    /// (#2544); empty for the default.
    public var group: String
    /// The SF Symbol its row wears (#2544); empty for the Lua mark.
    public var symbol: String
    /// The keys a `.sequence` node opens, each a binding of its
    /// own (#1871); nil on every other kind, the decoder refusing
    /// either half without the other.
    public var steps: [KeyBinding]?

    public init(
        combo: String = "",
        lua: String = "",
        kind: Kind = .custom,
        label: String = "",
        desc: String = "",
        group: String = "",
        symbol: String = "",
        steps: [KeyBinding]? = nil
    ) {
        self.combo = combo
        self.lua = lua
        self.kind = kind
        self.label = label
        self.desc = desc
        self.group = group
        self.symbol = symbol
        self.steps = steps
    }

    private enum CodingKeys: String, CodingKey {
        case combo
        case lua
        case kind
        case label
        case desc
        case group
        case symbol
        case steps
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )
        combo = try container.decode(String.self, forKey: .combo)
        lua = try container.decode(String.self, forKey: .lua)
        kind =
            try container.decodeIfPresent(
                Kind.self,
                forKey: .kind
            ) ?? .custom
        label =
            try container.decodeIfPresent(
                String.self,
                forKey: .label
            ) ?? ""
        desc =
            try container.decodeIfPresent(String.self, forKey: .desc)
            ?? ""
        group =
            try container.decodeIfPresent(String.self, forKey: .group)
            ?? ""
        symbol =
            try container.decodeIfPresent(String.self, forKey: .symbol)
            ?? ""
        steps = try container.decodeIfPresent(
            [KeyBinding].self,
            forKey: .steps
        )
        guard (kind == .sequence) == (steps != nil) else {
            throw DecodingError.dataCorruptedError(
                forKey: .steps,
                in: container,
                debugDescription: "steps belong to a sequence alone"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(
            keyedBy: CodingKeys.self
        )
        try container.encode(combo, forKey: .combo)
        try container.encode(lua, forKey: .lua)
        try container.encode(kind, forKey: .kind)
        try container.encode(label, forKey: .label)
        // Sparse: a binding carrying none of the three writes none
        // (#2544).
        if !desc.isEmpty { try container.encode(desc, forKey: .desc) }
        if !group.isEmpty { try container.encode(group, forKey: .group) }
        if !symbol.isEmpty {
            try container.encode(symbol, forKey: .symbol)
        }
        try container.encodeIfPresent(steps, forKey: .steps)
    }

    /// What the binding says of itself, the three fields whole
    /// (`KeyBindingMeta`, #2544).
    public var meta: KeyBindingMeta {
        get { KeyBindingMeta(desc: desc, group: group, symbol: symbol) }
        set {
            desc = newValue.desc
            group = newValue.group
            symbol = newValue.symbol
        }
    }

    /// Compares equality of binding content ignoring transient UUID.
    public static func == (
        lhs: KeyBinding,
        rhs: KeyBinding
    ) -> Bool {
        lhs.combo == rhs.combo && lhs.lua == rhs.lua
            && lhs.kind == rhs.kind && lhs.label == rhs.label
            && lhs.meta == rhs.meta && lhs.steps == rhs.steps
    }

    /// Semantic identity for the override cascade (#55): combo +
    /// lua only. The import classifier may upgrade `kind`/`label`,
    /// and that must never read as divergence from the base, or an
    /// unchanged edit session persists spurious overrides. A
    /// sequence is one unit and compares whole, its name included
    /// (#1871), but how a step is filed is no divergence there
    /// either (#4294).
    public func sameAction(as other: KeyBinding) -> Bool {
        guard let steps, let others = other.steps else {
            return combo == other.combo && lua == other.lua
                && isSequence == other.isSequence
        }
        return combo == other.combo && label == other.label
            && meta == other.meta && steps.count == others.count
            && zip(steps, others).allSatisfy { $0.sameStep(as: $1) }
    }

    /// `sameAction` for a sequence's step, whose own words count: a
    /// label two kinds spell apart is the classifier's.
    private func sameStep(as other: KeyBinding) -> Bool {
        sameAction(as: other) && meta == other.meta
            && (kind != other.kind || label == other.label)
    }
}
