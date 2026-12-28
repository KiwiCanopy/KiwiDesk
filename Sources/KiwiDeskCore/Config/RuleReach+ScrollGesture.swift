import Foundation

// The scroll gestures as a `RuleReachTable` (#1656): a key is one
// `ScrollGestureField`. The base holds every field, so no profile
// ever leaves one out — a row reaches all profiles or a list.

extension RuleReachTable where Value == ScrollGestureValue {
    /// The family, from the stored base and each profile's sparse
    /// override.
    public static func scrollGestures(
        base: ScrollGestureBase,
        overrides: [(profile: String, override: ScrollGestureOverride?)]
    ) -> Self {
        var entries: [String: [String: ScrollGestureValue?]] = [:]
        for (profile, override) in overrides {
            entries[profile] = (override?.fields ?? [:]).mapValues {
                .some($0)
            }
        }
        return Self(
            base: base.fields,
            entries: entries,
            profiles: overrides.map(\.profile)
        )
    }

    /// The base as the table now holds it, over `original` for a
    /// field the table lacks.
    public func scrollGestureBase(
        original: ScrollGestureBase
    ) -> ScrollGestureBase {
        original.writing(base)
    }

    /// `profile`'s own fields as the table holds them, one equal to
    /// the base included (#4415); nil where it has none.
    public func scrollGestureOverride(
        for profile: String
    ) -> ScrollGestureOverride? {
        let override = ScrollGestureOverride(
            fields: (entries[profile] ?? [:]).compactMapValues { $0 }
        )
        return override.isEmpty ? nil : override
    }
}
