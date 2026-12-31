import Foundation

/// A held Space's record in the session snapshot (#1646): on its
/// own Space record, in every capture — a quit's, the crash
/// autosave, an in-place restart's — so a restart and a crash
/// both bring the hold back. A stored cross-version shape.
extension StateSnapshot {
    /// Where the Space came from, and the windows it holds that
    /// are not live members — a hidden app's, one on another
    /// Desktop — which the record's own `windows` cannot list.
    public struct HeldRecord: Codable, Sendable, Equatable {
        public let origin: HeldOrigin
        public let remembered: [UInt32]

        public init(origin: HeldOrigin, remembered: [WindowID]) {
            self.origin = origin
            self.remembered = remembered.map(\.raw)
        }

        private enum CodingKeys: String, CodingKey {
            case origin, remembered
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            origin = try c.decode(HeldOrigin.self, forKey: .origin)
            remembered =
                try c.decodeIfPresent([UInt32].self, forKey: .remembered)
                ?? []
        }
    }

    /// This snapshot with each window record transformed and
    /// every other field as captured.
    func mappingWindowRecords(
        _ transform: (WindowRecord) -> WindowRecord
    ) -> StateSnapshot {
        var copy = self
        copy.windows = windows.map(transform)
        return copy
    }

    /// This snapshot with Space ids renamed — the records, the
    /// active Space, the pocket windows' rows and the temporary
    /// lineups' cells.
    func renamingSpaces(_ renames: [SpaceID: SpaceID]) -> StateSnapshot {
        guard !renames.isEmpty else { return self }
        func renamed(_ raw: String) -> String {
            renames[SpaceID(raw)]?.raw ?? raw
        }
        var copy = self
        copy.spaces = spaces.map { $0.renamed(to: renamed($0.id)) }
        copy.activeSpace = activeSpace.map(renamed)
        for index in copy.pocket.indices {
            // Another arrangement's Space of that name stays.
            guard let place = copy.pocket[index].place,
                let new = renames[place.space],
                let record = spaces.first(where: {
                    $0.id == place.space.raw
                }),
                place.arrangement
                    == (record.held == nil
                        ? arrangement : record.held?.origin.arrangement)
            else { continue }
            copy.pocket[index].place?.space = new
        }
        copy.temporaryLineups = temporaryLineups?.map { lineup in
            var lineup = lineup
            lineup.mapSpaces { renames[$0] ?? $0 }
            return lineup
        }
        return copy
    }
}

extension StateCoordinator {
    /// The hold of live Space `id`, if it is held. A hold with no
    /// live Space has no record: nothing it names is a member the
    /// snapshot lists, so it ends at a restart.
    func heldRecord(of id: SpaceID) -> StateSnapshot.HeldRecord? {
        guard let origin = heldSpaces[id] else { return nil }
        return StateSnapshot.HeldRecord(
            origin: origin,
            remembered: pendingFilings(in: id)
        )
    }
}
