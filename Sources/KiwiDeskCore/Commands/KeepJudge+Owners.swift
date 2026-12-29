import Foundation

extension KeepJudge {
    /// The newer-format latch on the files `owner`'s keep writes.
    func latch(of owner: KeepOwner) -> NotKeepable? {
        let latched: Bool
        switch owner {
        case .profile: latched = profileIsNewer
        case .sharedLook: latched = sidecarIsNewer
        case .sharedRules: latched = sidecarIsNewer || profileIsNewer
        case .initLua, .none: latched = false
        }
        return latched ? .newerFormat : nil
    }

    /// A leaf that is the shared value itself, or one the tiling
    /// toggle's profiles follow; no profile is needed to keep it.
    static func isShared(_ path: [String]) -> Bool {
        path.first == KeepRoot.shared || KeepTilingBase(path: path) != nil
    }

    /// The shared values as `gui.json` stores them.
    static func sharedDocument(_ rules: RuleReachSnapshot) -> JSONValue {
        KeepTilingBase.allCases.reduce(
            .object(KeepFamily.document { $0.stored(rules, nil) })
        ) { document, base in
            KeepPointer.setting(
                .bool(base.read(rules)),
                at: KeepTilingBase.group + [base.rawValue],
                in: document
            )
        }
    }

    func sharedVerdict(of path: [String]) -> TouchedLeaf {
        let value = KeepPointer.value(at: path, in: live)
        let known =
            KeepFamily.leaf(at: path) != nil
            || KeepTilingBase(path: path) != nil
        let refusal: NotKeepable?
        if !known {
            refusal = .unknown
        } else if !guiManaged {
            refusal = .luaOwned
        } else if sidecarIsNewer {
            refusal = .newerFormat
        } else if let storedShared {
            // A path neither side holds names no setting.
            let stored = KeepPointer.value(at: path, in: storedShared)
            refusal = value == nil && stored == nil ? .unknown : nil
        } else {
            refusal = .notWritten
        }
        let owner: KeepOwner
        switch refusal {
        case .unknown?, .notWritten?: owner = .none
        case .luaOwned?: owner = .initLua
        default: owner = .sharedRules
        }
        return TouchedLeaf(
            id: KeepPointer.string(path),
            owner: owner,
            notKeepable: refusal,
            stored: refusal == nil && holds(path),
            value: value
        )
    }

    /// The edit a keep of `path` makes: the one place both the owner
    /// above and the write read, so they agree (#1685).
    func edit(of path: [String]) -> (family: KeepFamily, edit: KeepEdit)? {
        guard let leaf = KeepFamily.leaf(at: path) else { return nil }
        let value = KeepPointer.value(at: path, in: live)
        let place: KeepPlace
        if leaf.isShared {
            place = .shared
        } else if liveOwn.contains(path) {
            place = .own
        } else if value == nil, leaf.family.hasShared {
            // Its shared value went; every own one stays.
            place = .shared
        } else {
            place = .page
        }
        return (
            leaf.family, KeepEdit(path: leaf.path, value: value, place: place)
        )
    }

    /// Whether keeping `path` writes the shared value; nil where the
    /// files could not be read.
    func isKeptShared(_ path: [String]) -> Bool? {
        guard let rules, let page, let (family, edit) = edit(of: path) else {
            return nil
        }
        return family.isShared(rules, edit, page)
    }

    /// Whether a settings leaf belongs to a look — under one of
    /// the look's styling or colour paths.
    static func isLookLeaf(_ path: [String]) -> Bool {
        (LookKeys.all + ColorPaletteKeys.all).contains {
            let look = $0.split(separator: ".").map(String.init)
            return path.starts(with: look)
        }
    }
}
