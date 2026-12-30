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
        } else if owesAppWide, KeepTilingBase(path: path) != nil {
            refusal = .notAdopted
        } else if let storedShared {
            // A path neither side holds names no setting.
            let stored = KeepPointer.value(at: path, in: storedShared)
            refusal = value == nil && stored == nil ? .unknown : nil
        } else {
            refusal = .notWritten
        }
        let owner: KeepOwner
        switch refusal {
        case .unknown?, .notWritten?, .notAdopted?: owner = .none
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
        if dropsOwn(path) {
            // Over another shared value the file holds, the value in
            // effect stays the profile's own.
            place = sharedIsStored(for: path) ? .follow : .own
        } else if !leaf.isShared, liveOwn.contains(path) {
            place = .own
        } else {
            // A followed value is the shared one: every own one stays.
            place = leaf.family.hasShared ? .shared : .page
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

    /// Whether a restore dropped the live profile's own value at `path`
    /// and the file still has it (#4363). A value the file alone holds
    /// for another reason is not a drop: its keep leaves it.
    func dropsOwn(_ path: [String]) -> Bool {
        droppedOwn.contains(path) && storedOwn.contains(path)
            && !liveOwn.contains(path)
    }

    /// Whether the file has to lose its entry at `path` to hold what is
    /// live, though the value in effect may be equal.
    func owesDrop(_ path: [String]) -> Bool {
        dropsOwn(path) && sharedIsStored(for: path)
    }

    private func sharedIsStored(for path: [String]) -> Bool {
        let shared = [KeepRoot.shared] + path
        guard let storedShared else { return false }
        return KeepPointer.value(at: shared, in: live)
            == KeepPointer.value(at: shared, in: storedShared)
    }

    /// The live profile's own values a keep of `paths` would move in
    /// its file: each matched the shared value there without an entry
    /// of its own, so it is written beside the shared one.
    func unsettled(by paths: [[String]]) -> [[String]] {
        paths.compactMap { path in
            guard Self.isShared(path) else { return nil }
            let own = Array(path.dropFirst())
            guard liveOwn.contains(own), !storedOwn.contains(own),
                !paths.contains(own), let stored,
                KeepPointer.value(at: own, in: live)
                    == KeepPointer.value(at: own, in: stored)
            else { return nil }
            return own
        }
    }
}
