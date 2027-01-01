import Foundation

/// Each profile's rows of a table by chord and by action, built once
/// so a page of rows asks without a scan per row and profile (#2783).
public struct KeyRowIndex: Equatable, Sendable {
    private var byChord: [String: [KeyRowPlace: [KeyRow]]] = [:]
    private var byAction: [String: [String: [KeyRowTable.Held]]] = [:]

    public init(_ table: KeyRowTable) {
        // One place per spelling: the profiles share most rows.
        var places: [String: KeyRowPlace] = [:]
        for profile in table.profiles {
            var chords: [KeyRowPlace: [KeyRow]] = [:]
            var actions: [String: [KeyRowTable.Held]] = [:]
            for held in table.held(by: profile) {
                guard let key = held.row.key else { continue }
                actions[key, default: []].append(held)
                let text = Self.text(held.row)
                guard let place = places[text] ?? KeyRowPlace(held.row)
                else { continue }
                places[text] = place
                chords[place, default: []].append(held.row)
            }
            byChord[profile] = chords
            byAction[profile] = actions
        }
    }

    private static func text(_ row: KeyRow) -> String {
        row.layer + "\u{1F}" + row.binding.combo
    }

    /// The row of another action `profile` has on `row`'s chord.
    public func rival(of row: KeyRow, for profile: String) -> KeyRow? {
        KeyRowPlace(row).flatMap { byChord[profile]?[$0] }?
            .first { $0.key != row.key }
    }

    /// The rows `profile` has of `row`'s action.
    public func ofAction(_ row: KeyRow, for profile: String)
        -> [KeyRowTable.Held]
    {
        row.key.flatMap { byAction[profile]?[$0] } ?? []
    }
}
