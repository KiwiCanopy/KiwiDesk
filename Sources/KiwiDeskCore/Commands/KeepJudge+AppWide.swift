import Foundation

/// The app-wide values a keep stores in `gui.json` (#4461), which need
/// no profile. The tiling toggle's three are `KeepTilingBase`'s.
extension KeepJudge {
    /// The lens list, kept whole: an array is one leaf.
    static let lensPath = [
        KeepRoot.appWide,
        "kiwivision",
        AppWideSettings.Vision.CodingKeys.lenses.rawValue,
    ]

    /// Whether `keepAppWide` writes the leaf at `path`.
    static func isAppWide(_ path: [String]) -> Bool {
        path.first == KeepRoot.appWide && !isShared(path)
    }

    func holdsAppWide(_ path: [String]) -> Bool {
        guard let storedAppWide else { return false }
        return KeepPointer.value(at: path, in: live)
            == KeepPointer.value(at: path, in: storedAppWide)
    }

    func appWideVerdict(of path: [String]) -> TouchedLeaf {
        let refusal: NotKeepable?
        if !namesAppWideLeaf(path) {
            refusal = .unknown
        } else if !guiManaged {
            refusal = .luaOwned
        } else if let latched = latch(of: .appWide) {
            refusal = latched
        } else if owesAppWide {
            refusal = .notAdopted
        } else if path == Self.lensPath, hasLensFade {
            refusal = .lensFade
        } else if path == Self.lensPath, lensMarksAreNewer {
            refusal = .newerFormat
        } else {
            refusal = nil
        }
        let owner: KeepOwner
        switch refusal {
        case .unknown?, .notAdopted?: owner = .none
        case .luaOwned?: owner = .initLua
        default: owner = .appWide
        }
        return TouchedLeaf(
            id: KeepPointer.string(path),
            owner: owner,
            notKeepable: refusal,
            stored: refusal == nil && holdsAppWide(path),
            value: KeepPointer.value(at: path, in: live)
        )
    }

    /// Whether `path` is a leaf a group can hold, or one live or
    /// `gui.json` does, or a reported one of an open-keyed map neither
    /// side holds any more (#4526). A group is none: `tiling`'s would
    /// pass the door its values take.
    private func namesAppWideLeaf(_ path: [String]) -> Bool {
        let leaf = Array(path.dropFirst())
        return pathsAreReported
            && AppWideSettings.openKeyed.contains(leaf.dropLast())
            || AppWideSettings.everyLeaf.contains(leaf)
            || [live, storedAppWide].contains { side in
                side.map { KeepPointer.isLeaf(path, in: $0) } ?? false
            }
    }
}
