import Foundation

/// Why a lens name is refused (ruling 39).
public enum LensNameRefusal: Equatable, Sendable {
    case empty
    /// Over `AppWideSettings.lensNameLimit` characters.
    case tooLong
    /// Another lens has it, ignoring case.
    case taken(String)

    /// The refusal for `raw` among `others`' names, nil where it
    /// may stand.
    public static func of(
        _ raw: String,
        among others: [String]
    ) -> Self? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return .empty }
        if name.count > AppWideSettings.lensNameLimit { return .tooLong }
        if let holder = others.first(where: {
            AppWideSettings.sameLens($0, name)
        }) {
            return .taken(holder)
        }
        return nil
    }
}
