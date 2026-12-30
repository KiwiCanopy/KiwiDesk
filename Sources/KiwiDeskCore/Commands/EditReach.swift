/// Which profiles a delete or a restore of shared shortcuts reaches.
public enum EditReach: String, APIChoiceType, Sendable {
    case profile
    case everyProfile = "every_profile"

    /// The reach `value` names, the live profile where it is left out;
    /// nil for a word that is none.
    static func read(_ value: JSONValue?) -> EditReach? {
        guard let value, value != .null else { return .profile }
        return value.stringValue.flatMap(EditReach.init)
    }
}
