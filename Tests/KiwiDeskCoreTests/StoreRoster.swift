@testable import KiwiDeskCore

/// The stored properties of `owner` whose type names `id`, by label:
/// the roster every door register reads (#4001). Closures (the
/// machine seams) are skipped.
func storeRoster(of owner: Any, naming id: String) -> [String: Any] {
    var found: [String: Any] = [:]
    for child in Mirror(reflecting: owner).children {
        guard let label = child.label else { continue }
        let type = String(describing: type(of: child.value))
        guard type.contains(id), !type.contains("->") else { continue }
        found[label] = child.value
    }
    return found
}

/// Several owners' rosters in one, each store as `owner.label`.
func storeRoster(
    owners: KeyValuePairs<String, Any>,
    naming id: String
) -> [String: Any] {
    var found: [String: Any] = [:]
    for (name, owner) in owners {
        for (label, value) in storeRoster(of: owner, naming: id) {
            found["\(name).\(label)"] = value
        }
    }
    return found
}

/// Whether `value` names `id` anywhere inside it.
func storeNames<ID: Equatable>(_ value: Any, _ id: ID) -> Bool {
    if let found = value as? ID { return found == id }
    return Mirror(reflecting: value).children.contains {
        storeNames($0.value, id)
    }
}

/// The rendered value a dictionary inside `value` keys by `id`; nil
/// where none does, as in a set.
func storeEntry<ID: Equatable>(_ value: Any, _ id: ID) -> String? {
    let mirror = Mirror(reflecting: value)
    if mirror.displayStyle == .dictionary {
        for child in mirror.children {
            let pair = Array(Mirror(reflecting: child.value).children)
            if pair.count == 2, pair[0].value as? ID == id {
                return String(describing: pair[1].value)
            }
        }
    }
    for child in mirror.children {
        if let found = storeEntry(child.value, id) { return found }
    }
    return nil
}
