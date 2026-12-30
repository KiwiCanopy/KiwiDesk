import Foundation

/// The layer a `shortcut.*` verb edits (#4363): its last, optional
/// argument, the default layer where it is left out.
extension KiwiCore {
    struct ShortcutRefusal: Error {
        let reason: String
    }

    /// The live page and the layer of it `value` names; null and an
    /// empty text name the default one. An unknown layer is refused,
    /// never made. A named one waits for unsaved edits in Settings,
    /// whose page may have renamed or deleted it.
    func shortcutLayer(
        _ value: JSONValue?
    ) -> Result<
        (snapshot: RuleReachSnapshot, page: String, layer: String),
        ShortcutRefusal
    > {
        func refuse(_ reason: String) -> ShortcutRefusal {
            ShortcutRefusal(reason: reason)
        }
        var wanted = KeyLayer.defaultName
        if let value, value != .null {
            guard let text = value.stringValue else {
                return .failure(refuse("expected a layer's name"))
            }
            let name = text.trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { wanted = name }
        }
        guard let (snapshot, page) = shortcutPage() else {
            return .failure(refuse(Self.noShortcutPageReason("shortcut")))
        }
        if wanted != KeyLayer.defaultName, settingsLink.isDraftDirty() {
            return .failure(refuse(Self.unsavedDraft))
        }
        if let reason = missingLayer(wanted, in: snapshot, page) {
            // An add takes no name another profile's own layer has.
            switch snapshot.layerAdmission(
                wanted,
                editing: page,
                isLoaded: true,
                order: profiles.list()
            ) {
            case .new, .rejoin:
                return .failure(refuse(reason + "; add it with layer.add"))
            case .clash, .sharedElsewhere:
                return .failure(refuse(reason))
            }
        }
        return .success((snapshot, page, wanted))
    }

    /// Why `page` cannot edit layer `name`: it has none by that name.
    func missingLayer(
        _ name: String,
        in snapshot: RuleReachSnapshot,
        _ page: String
    ) -> String? {
        let table = snapshot.layerTable
        guard table.resolved(name, for: page) == nil else { return nil }
        let holders = snapshot.layerHolders(name, in: profiles.list())
        let elsewhere =
            holders.isEmpty
            ? "" : "; found in \(holders.joined(separator: ", "))"
        return "no layer named \(name) in \(page)" + elsewhere
    }

    /// A command's arguments, a list or one by one, and the layer that
    /// may follow a list. Lua's empty table arrives as an object.
    static func boundArguments(
        _ rest: ArraySlice<JSONValue>
    ) -> (given: [JSONValue], layer: JSONValue?) {
        guard let first = rest.first, rest.count <= 2 else {
            return (Array(rest), nil)
        }
        if let list = first.arrayValue {
            return (list, rest.dropFirst().first)
        }
        if first.objectValue?.isEmpty == true {
            return ([], rest.dropFirst().first)
        }
        return (Array(rest), nil)
    }

    static func noShortcutPageReason(_ family: String) -> String {
        "The \(family) verbs need a saved profile live and a "
            + "config that init.lua does not own"
    }
}

extension RuleReachSnapshot {
    /// The profiles of `order` that have layer `name`.
    func layerHolders(_ name: String, in order: [String]) -> [String] {
        let table = layerTable
        return order.filter {
            table.profiles.contains($0)
                && table.resolved(name, for: $0) != nil
        }
    }
}
