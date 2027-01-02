import Foundation

extension KeepJudge {
    /// Whether `path` is a gap number beneath a group that follows the
    /// border live and as stored (#4608). No gap shows it and both
    /// sides read "Focus border width", so it is no unsaved change.
    func isBeneathFollowingGap(_ path: [String]) -> Bool {
        guard let stored,
            path.starts(with: [
                KeepRoot.settings, TilingSettings.CodingKeys.gap.rawValue,
            ])
        else { return false }
        return path.indices.contains { index in
            guard GapSetting.Group(rawValue: path[index]) != nil else {
                return false
            }
            let list =
                path[..<index] + [GapSetting.CodingKeys.border.rawValue]
            return [live, stored].allSatisfy {
                guard
                    case .array(let groups)? = KeepPointer.value(
                        at: Array(list),
                        in: $0
                    )
                else { return false }
                return groups.contains(.string(path[index]))
            }
        }
    }
}
