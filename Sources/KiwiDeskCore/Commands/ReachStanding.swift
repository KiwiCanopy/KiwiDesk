import Foundation

/// Which profiles hold the value one page has for a key.
struct ReachStanding: Equatable {
    var isShared: Bool
    /// The profiles with the page's own value, the page among them.
    var users: [String]
    /// The profiles with another one.
    var differing: [String]
}

extension RuleReachTable {
    /// How `editing`'s value for `key` stands; nil where it has none.
    func standing(_ key: String, editing: String) -> ReachStanding? {
        guard resolved(key, for: editing) != nil else { return nil }
        let sharers = sharers(of: key, editing: editing)
        return ReachStanding(
            isShared: follows(key, editing),
            users: profiles.filter(sharers.contains),
            differing: differing(key, editing: editing)
        )
    }

    /// Gives `editing`'s value for `key` to `reach`, as a pick on an
    /// "Applies to" checklist does.
    mutating func pick(_ key: String, _ reach: RuleReach, editing: String) {
        guard let value = resolved(key, for: editing) else { return }
        apply(key, value: value, reach: reach, editing: editing)
    }
}

extension KeyRowTable {
    /// How the row `row` of `editing` stands.
    func standing(_ row: KeyRow, editing: String) -> ReachStanding {
        var standing = ReachStanding(isShared: true, users: [], differing: [])
        for profile in profiles {
            let held = held(by: profile)
            if let same = held.first(where: { $0.row.runsAs(row) }) {
                standing.users.append(profile)
                if profile == editing { standing.isShared = !same.isOwn }
            } else if held.contains(where: {
                $0.row.sharesAction(with: row) || $0.row.sharesChord(with: row)
            }) {
                standing.differing.append(profile)
            }
        }
        return standing
    }
}

/// What a `set_reach` id names.
enum ReachTarget {
    case value(KeepFamily, [String])
    case tiling(KeepTilingBase)
    /// A shortcut, by its layer and chord.
    case shortcut(String, String)
    case layer(String)

    static let shortcuts = "shortcuts"
    static let layers = "layers"
    private static let lenses = "lenses"

    init?(_ path: [String]) {
        switch path.first {
        case Self.shortcuts? where path.count == 3:
            self = .shortcut(path[1], path[2])
        case Self.layers? where path.count == 2:
            self = .layer(path[1])
        default:
            if let base = KeepTilingBase(path: path) {
                self = .tiling(base)
            } else if let leaf = KeepFamily.leaf(at: path), !leaf.isShared {
                self = .value(leaf.family, leaf.path)
            } else {
                return nil
            }
        }
    }

    /// The keyboard layer the row sits in, whose profiles alone can
    /// have it.
    var layer: String? {
        switch self {
        case .value(let family, let path):
            return family.root == KeepRoot.gesture ? path.first : nil
        case .shortcut(let layer, _): return layer
        case .tiling, .layer: return nil
        }
    }

    /// The lens `path` names. It is no case: a lens is app-wide, with
    /// no value of the live profile's to give (`setLensReach`).
    static func lens(at path: [String]) -> String? {
        path.count == 2 && path[0] == lenses ? path[1] : nil
    }

    static func lensID(_ name: String) -> String {
        KeepPointer.string([lenses, name])
    }

    /// The id of the shortcut on `chord`.
    static func shortcutID(_ chord: String, layer: String) -> String {
        KeepPointer.string([shortcuts, layer, chord])
    }
}
