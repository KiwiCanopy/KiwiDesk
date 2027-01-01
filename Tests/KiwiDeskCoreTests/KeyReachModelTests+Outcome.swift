import Foundation

@testable import KiwiDeskCore

/// What a Save owes whoever asked, read from the files alone: neither
/// the model nor the encoder is asked how it got there.
extension KeyReachModelTests {
    /// Whether what left everyone is gone, and a row that turned shared
    /// is its action's one shared key wherever it runs (#4395, #4440).
    static func leavesOneKey(
        _ desk: KeyDesk,
        _ page: String,
        from start: Oracle,
        _ wanted: Set<String>,
        _ opened: [Oracle.Row: Oracle.Shared],
        _ fates: [Oracle.Row: Oracle.Fate],
        _ added: [Oracle.Added]
    ) -> Bool {
        let others = desk.overrides.map(\.profile).filter { $0 != page }
        for (row, fate) in fates where fate == .everywhere {
            guard let gone = opened[row]?.asRun, !wanted.contains(gone)
            else { continue }
            // An own row is others' too where one was given it.
            if case .own(let chord) = row, start.twins(page, chord).isEmpty {
                continue
            }
            if others.contains(where: { desk.runs($0).contains(gone) }) {
                return false
            }
        }
        var turned = added.compactMap { row -> Oracle.Shared? in
            guard case .shared = row.reach else { return nil }
            return .init(chord: row.chord, action: row.action)
        }
        for (row, fate) in fates {
            guard case .own = row,
                case .at(let chord, let action, .shared) = fate
            else { continue }
            turned.append(.init(chord: chord, action: action))
        }
        // A row the page stands on is no longer its to give up, and
        // beside one that stays only what just left is.
        var stays: Set<String> = []
        var isShown: Set<String> = []
        for (row, fate) in fates {
            guard case .shared = row, case .at(_, let action, _) = fate
            else { continue }
            if let was = opened[row] { stays.insert(was.asRun) }
            isShown.insert(action)
        }
        for row in added where start.shared.values.contains(row.asShared) {
            isShown.insert(row.action)
        }
        let had = Set(opened.values.map(\.asRun))
        let base = desk.runs(nil)
        for row in turned
        where base.contains(row.asRun) && !start.shared.values.contains(row) {
            let old = base.subtracting(wanted).subtracting(stays).filter {
                $0.hasSuffix(" " + row.action)
                    && (!isShown.contains(row.action) || had.contains($0))
            }
            for name in others where desk.runs(name).contains(row.asRun) {
                let own = desk.file(name)
                guard !own.contains(row.asRun) else { continue }
                let runs = desk.runs(name).subtracting(own)
                if !runs.isDisjoint(with: old) { return false }
            }
        }
        return true
    }
}

extension KeyReachOracle.Added {
    var asShared: KeyReachOracle.Shared { .init(chord: chord, action: action) }
}
