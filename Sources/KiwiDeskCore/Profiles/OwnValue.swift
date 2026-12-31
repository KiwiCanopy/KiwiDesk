import Foundation

/// One kind of value a profile may store as its own: what a save under
/// another name copies, and what its reply calls it (#4519).
struct OwnValue {
    let name: String
    let take: (inout Profile, Profile?) -> Void
    let isReplaced: (_ before: Profile, _ after: Profile) -> Bool

    private init<Value: Equatable>(
        _ name: String,
        _ path: WritableKeyPath<Profile, Value?>
    ) {
        self.name = name
        take = { $0[keyPath: path] = $1?[keyPath: path] }
        isReplaced = { before, after in
            before[keyPath: path] != nil
                && before[keyPath: path] != after[keyPath: path]
        }
    }

    static var all: [OwnValue] {
        [
            OwnValue("shortcuts", \.layers),
            OwnValue(KeepRoot.appRules, \.appRules),
            OwnValue(KeepRoot.titledAppRules, \.titledAppRules),
            OwnValue(KeepRoot.floatRules, \.floatRules),
            OwnValue("ignore_rules", \.ignoreRules),
            OwnValue(KeepRoot.tileRules, \.tileRules),
            OwnValue(KeepRoot.scrollGesture, \.scrollGesture),
            OwnValue(KeepRoot.gesture, \.gesture),
            OwnValue(KeepRoot.spaceHistory, \.spaceHistory),
            OwnValue(KeepRoot.modeCycle, \.modeCycle),
            OwnValue(KeepRoot.focusWrap, \.focusWrap),
            OwnValue(KeepRoot.floatAutomatically, \.floatAutomatically),
            OwnValue("lenses", \.lensReach),
        ]
    }
}
