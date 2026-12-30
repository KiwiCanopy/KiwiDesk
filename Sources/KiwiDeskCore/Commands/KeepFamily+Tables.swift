import Foundation

/// How a table's keys read as a path below the root, and back.
struct KeepKeys: Sendable {
    let depth: Int
    let path: @Sendable (String) -> [String]
    let key: @Sendable ([String]) -> String?

    /// The one key of a family that holds one value.
    static func one(_ key: String) -> Self {
        Self(depth: 0, path: { _ in [] }, key: { _ in key })
    }

    /// One path part a key, canonical through `normalized`.
    static func each(
        _ normalized: @escaping @Sendable (String) -> String = { $0 }
    ) -> Self {
        Self(depth: 1, path: { [$0] }, key: { $0.first.map(normalized) })
    }

    /// `<layer>/<gesture>`: a table key's separator is no wire
    /// spelling.
    static let gestures = Self(
        depth: 2,
        path: { spelling in
            LayerGestureKey(spelling: spelling).map {
                [$0.layer, $0.key.spelling]
            } ?? [KeyLayer.defaultName, spelling]
        },
        key: { path in
            guard path.count == 2 else { return nil }
            return LayerGestureKey(path[0], spelling: path[1])?.spelling
        }
    )
}

/// How a table's value reads as JSON, and back for its key.
struct KeepCoding<Value: Sendable>: Sendable {
    let json: @Sendable (Value) -> JSONValue?
    let value: @Sendable (JSONValue, _ key: String) -> Value?
}

extension KeepCoding where Value: Codable {
    static var stored: Self {
        Self(
            json: { JSONValue(encoding: $0) },
            value: { json, _ in
                guard let data = try? JSONEncoder().encode(json) else {
                    return nil
                }
                return try? JSONDecoder().decode(Value.self, from: data)
            }
        )
    }
}

extension KeepFamily {
    /// The page a live table answers under.
    static let livePage = "live"

    /// A family stored as a reach table. `live` builds the same table
    /// from the running values, its one profile the live one.
    static func values<Value: Hashable & Sendable>(
        _ root: String,
        table: String,
        _ stored:
            @escaping @Sendable () -> WritableKeyPath<
                RuleReachSnapshot, RuleReachTable<Value>
            >,
        keys: KeepKeys,
        coding: KeepCoding<Value>,
        hasShared: Bool = true,
        live:
            @escaping @MainActor @Sendable (KiwiCore) -> RuleReachTable<Value>
    ) -> Self {
        let json: @Sendable ([String: Value]) -> JSONValue? = { values in
            if keys.depth == 0 {
                return values.values.first.flatMap(coding.json)
            }
            return values.reduce(JSONValue.object([:])) { root, entry in
                KeepPointer.setting(
                    coding.json(entry.value),
                    at: keys.path(entry.key),
                    in: root
                )
            }
        }
        let sides: @Sendable (RuleReachTable<Value>, String?) -> KeepSides = {
            table,
            page in
            KeepSides(
                inEffect: page.flatMap { json(table.resolved(for: $0)) },
                shared: json(table.base),
                own: Set(
                    page.map { table.ownKeys(of: $0).map(keys.path) } ?? []
                )
            )
        }
        return Self(
            root: root,
            table: table,
            depth: keys.depth,
            hasShared: hasShared,
            live: { sides(live($0), livePage) },
            stored: { sides($0[keyPath: stored()], $1) },
            isShared: { snapshot, edit, page in
                switch edit.place {
                case .shared: return true
                case .own, .follow: return false
                case .page:
                    guard let key = keys.key(edit.path) else { return false }
                    return snapshot[keyPath: stored()].defaultReach(
                        of: key,
                        editing: page,
                        isLoaded: true
                    ).isShared
                }
            },
            write: { snapshot, edits, page in
                for edit in edits {
                    guard let key = keys.key(edit.path) else { continue }
                    let value = edit.value.flatMap { coding.value($0, key) }
                    // One this build cannot read back is not written.
                    guard (value == nil) == (edit.value == nil) else {
                        continue
                    }
                    snapshot[keyPath: stored()].keep(
                        key,
                        value: value,
                        at: edit.place,
                        editing: page
                    )
                }
            },
            reached: { before, after, edits in
                after[keyPath: stored()].profilesChanged(
                    from: before[keyPath: stored()],
                    keys: Set(edits.compactMap { keys.key($0.path) })
                )
            },
            standing: { snapshot, path, page in
                keys.key(path).flatMap {
                    snapshot[keyPath: stored()].standing($0, editing: page)
                }
            },
            pick: { snapshot, path, reach, page in
                guard let key = keys.key(path) else { return }
                snapshot[keyPath: stored()].pick(key, reach, editing: page)
            }
        )
    }

    /// A list of `app` and `app:title` rules, each a leaf of its own
    /// where the table keeps one entry an app.
    static func rules(
        _ root: String,
        table: String,
        _ stored:
            @escaping @Sendable () -> WritableKeyPath<
                RuleReachSnapshot, RuleReachTable<[String]>
            >,
        live: @escaping @MainActor @Sendable (KiwiCore) -> [String]
    ) -> Self {
        let app: @Sendable (KeepEdit) -> String = {
            RuleReachTable<[String]>.app(of: $0.path[0])
        }
        return Self(
            root: root,
            table: table,
            depth: 1,
            hasShared: false,
            live: { KeepSides(inEffect: json(rules: live($0))) },
            stored: { snapshot, page in
                KeepSides(
                    inEffect: page.map { page in
                        json(
                            rules: snapshot[keyPath: stored()]
                                .resolved(for: page).values.flatMap { $0 }
                        )
                    }
                )
            },
            isShared: { snapshot, edit, page in
                snapshot[keyPath: stored()].defaultReach(
                    of: app(edit),
                    editing: page,
                    isLoaded: true
                ).isShared
            },
            write: { snapshot, edits, page in
                guard let page else { return }
                for (app, edits) in Dictionary(grouping: edits, by: app) {
                    let table = snapshot[keyPath: stored()]
                    var rules = Set(table.resolved(app, for: page) ?? [])
                    for edit in edits {
                        if edit.value != nil {
                            rules.insert(edit.path[0])
                        } else {
                            rules.remove(edit.path[0])
                        }
                    }
                    snapshot[keyPath: stored()].keep(
                        app,
                        value: rules.isEmpty ? nil : rules.sorted(),
                        at: .page,
                        editing: page
                    )
                }
            },
            reached: { before, after, edits in
                after[keyPath: stored()].profilesChanged(
                    from: before[keyPath: stored()],
                    keys: Set(edits.map(app))
                )
            },
            standing: { snapshot, path, page in
                snapshot[keyPath: stored()].standing(
                    RuleReachTable<[String]>.app(of: path[0]),
                    editing: page
                )
            },
            pick: { snapshot, path, reach, page in
                snapshot[keyPath: stored()].pick(
                    RuleReachTable<[String]>.app(of: path[0]),
                    reach,
                    editing: page
                )
            }
        )
    }

    /// The rules as an object, since an array would diff as one leaf.
    private static func json(rules: [String]) -> JSONValue {
        .object(
            Dictionary(
                rules.map {
                    (AppTitleRule.normalizedRule($0), JSONValue.bool(true))
                },
                uniquingKeysWith: { first, _ in first }
            )
        )
    }
}
