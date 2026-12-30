/// Which profiles a delete or a restore of shared shortcuts reaches.
public enum EditReach: String, APIChoiceType, Sendable {
    case profile
    case everyProfile = "every_profile"
}
