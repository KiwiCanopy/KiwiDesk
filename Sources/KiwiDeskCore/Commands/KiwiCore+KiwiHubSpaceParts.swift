import Foundation

extension KiwiCore {
    /// `kiwihub.set_space_parts(parts)`: one list, or one argument
    /// per part; none at all leaves the Space's ID alone (#4460).
    func setKiwiHubSpaceParts(_ args: [JSONValue]) -> CommandResponse {
        let items: [JSONValue]
        if args.count == 1, let list = args.first?.arrayValue {
            items = list
        } else {
            items = args
        }
        let named = items.compactMap(\.stringValue)
            .compactMap(KiwiHubSpacePart.init(rawValue:))
        guard named.count == items.count else {
            return .expected(KiwiHubSpacePart.self)
        }
        let parts = Set(named)
        guard parts.count == named.count else {
            return .fail("expected each part once")
        }
        setAppWide(persisting: false) { $0.kiwiHubSpaceParts.set(parts) }
        return .ok()
    }
}
