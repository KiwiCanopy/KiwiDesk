import Foundation

extension DesktopBinding {
    /// One bound profile, the screen count it is bound for and the
    /// screen setup it is scoped to (#1609, #3644). An entry's
    /// identity is what it names, its count and its scope: one
    /// profile may be bound for several counts and setups on one
    /// Desktop.
    ///
    /// The profile is named by its stable `id` (#2324 ruling 11);
    /// `name` is then a LABEL a row reads while the profile is
    /// away, and nothing resolves the entry through it. An entry
    /// with no id is PENDING — a name bound before any profile
    /// carried it, or written before ids existed — and resolves by
    /// that name until `KiwiCore.promotePendingBindings` gives it
    /// the id of the file it names.
    public struct Entry: Hashable, Sendable, Codable {
        public let id: ProfileID?
        public let name: String
        /// The setup's screens as sorted fingerprints, as a
        /// `MonitorSet` keeps them; nil is ALL screen setups —
        /// what every entry written before the scope means.
        public let setup: [String]?
        /// The screen count the entry binds for (#3644 ▸ data-model
        /// ruling 6): a scoped entry's is its setup's length. Nil is
        /// NOT PINNED YET — an entry written before counts, or bound
        /// before its profile existed — which answers for every count
        /// its profile knows until `KiwiCore.promotePendingBindings`
        /// pins it, once, to the counts its profile knows then (ruling
        /// 2 of the roadmap questions).
        public let count: Int?

        public init(
            id: ProfileID? = nil,
            name: String,
            setup: [String]? = nil,
            count: Int? = nil
        ) {
            self.id = id
            self.name = name
            let setup = Self.canonical(setup)
            self.setup = setup
            self.count = setup?.count ?? count
        }

        /// What the entry names: its id, else its pending name.
        public enum Key: Hashable, Sendable {
            case id(ProfileID)
            case pending(String)
        }

        public var key: Key { id.map(Key.id) ?? .pending(name) }

        /// The same entry under the label `name`.
        func labelled(_ name: String) -> Entry {
            Entry(id: id, name: name, setup: setup, count: count)
        }

        /// The same entry pinned to `count`.
        func pinnedToCount(_ count: Int) -> Entry {
            Entry(id: id, name: name, setup: setup, count: count)
        }

        /// Equal by what it names, its count and its scope, never
        /// its label, which may be stale on another Mac.
        public static func == (lhs: Entry, rhs: Entry) -> Bool {
            lhs.key == rhs.key && lhs.setup == rhs.setup
                && lhs.count == rhs.count
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(key)
            hasher.combine(setup)
            hasher.combine(count)
        }

        /// A setup in `MonitorSet`'s canonical order; nil or empty
        /// is all screen setups.
        static func canonical(_ setup: [String]?) -> [String]? {
            guard let setup, !setup.isEmpty else { return nil }
            return MonitorSet(monitors: setup).sortedKey
        }

        /// A pending entry is stored as before ids: a bare name
        /// when scoped to all setups and not pinned,
        /// `{profile, setup}` or `{profile, screen_count}` otherwise.
        /// An entry with an id is `{id, name, setup?, screen_count?}`.
        /// A scoped entry stores no count: its setup says it.
        public init(from decoder: Decoder) throws {
            if let name = try? decoder.singleValueContainer()
                .decode(String.self)
            {
                self.init(name: name)
                return
            }
            let container = try decoder.container(
                keyedBy: CodingKeys.self
            )
            let setup = try container.decodeIfPresent(
                [String].self,
                forKey: .setup
            )
            if let setup, setup.isEmpty {
                throw DecodingError.dataCorruptedError(
                    forKey: .setup,
                    in: container,
                    debugDescription: "a scoped entry names no screens"
                )
            }
            let count = try container.decodeIfPresent(
                Int.self,
                forKey: .count
            )
            if let count, setup != nil || count < 1 {
                throw DecodingError.dataCorruptedError(
                    forKey: .count,
                    in: container,
                    debugDescription:
                        "a count is stored only unscoped, from 1"
                )
            }
            if let id = try container.decodeIfPresent(
                ProfileID.self,
                forKey: .id
            ) {
                self.init(
                    id: id,
                    name: try container.decode(String.self, forKey: .name),
                    setup: setup,
                    count: count
                )
                return
            }
            guard setup != nil || count != nil else {
                throw DecodingError.dataCorruptedError(
                    forKey: .setup,
                    in: container,
                    debugDescription: "a pending entry object is scoped"
                )
            }
            self.init(
                name: try container.decode(String.self, forKey: .profile),
                setup: setup,
                count: count
            )
        }

        /// The count a file stores: an unscoped entry's alone.
        private var storedCount: Int? { setup == nil ? count : nil }

        public func encode(to encoder: Encoder) throws {
            guard let id else {
                guard setup != nil || storedCount != nil else {
                    var single = encoder.singleValueContainer()
                    try single.encode(name)
                    return
                }
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(name, forKey: .profile)
                try container.encodeIfPresent(setup, forKey: .setup)
                try container.encodeIfPresent(storedCount, forKey: .count)
                return
            }
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(name, forKey: .name)
            try container.encodeIfPresent(setup, forKey: .setup)
            try container.encodeIfPresent(storedCount, forKey: .count)
        }

        private enum CodingKeys: String, CodingKey {
            case id
            case name
            case profile
            case setup
            case count = "screen_count"
        }
    }
}
