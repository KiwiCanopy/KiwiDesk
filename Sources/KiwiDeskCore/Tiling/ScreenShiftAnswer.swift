import Foundation

/// What the user answered the boxed-in offer for one arrangement
/// (#2756): a no, or a yes, stored under the arrangement the yes
/// produced with the screens it moved.
public enum ScreenShiftAnswer: Equatable, Sendable {
    case kept
    case shifted([String])

    /// The answer per arrangement, so a no is not asked again until
    /// the arrangement changes.
    static let storeKey = "screens.shift_answers"

    public init?(_ stored: String) {
        if stored == "kept" {
            self = .kept
        } else if stored.hasPrefix("shifted:") {
            self = .shifted(
                stored.dropFirst("shifted:".count)
                    .split(separator: ",").map(String.init)
            )
        } else {
            return nil
        }
    }

    public var stored: String {
        switch self {
        case .kept: return "kept"
        case .shifted(let ids):
            return "shifted:" + ids.joined(separator: ",")
        }
    }

    /// Every stored answer, by `ScreenShiftPlan.arrangementKey`.
    public static func all(in defaults: UserDefaults) -> [String: String] {
        defaults.dictionary(forKey: storeKey) as? [String: String] ?? [:]
    }

    /// Stores this answer under `key` beside the others.
    public func file(for key: String, in defaults: UserDefaults) {
        var answers = Self.all(in: defaults)
        answers[key] = stored
        defaults.set(answers, forKey: Self.storeKey)
    }
}
