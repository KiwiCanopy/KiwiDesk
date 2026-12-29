import Foundation

/// What a Space's row in KiwiHub's Desktop overview can show beside
/// the Space's ID, which it always shows (#4460); in drawn order.
public enum KiwiHubSpacePart: String, CaseIterable, Sendable,
    APIChoiceType
{
    case layout, icon
}

/// The parts that are on (`kiwihub.space_parts`, #4460): app-wide.
/// `nil` is the default and an empty list the ID alone. Names stay
/// strings, so a file that names a part of a later release still
/// decodes: an unknown name is skipped and kept. Renaming a part
/// owes a `ConfigMigration` step.
public struct KiwiHubSpaceParts: Equatable, Sendable {
    static let byDefault: Set<KiwiHubSpacePart> = [.icon]

    private(set) var stored: [String]?

    public init() {}

    init(stored: [String]?) { self.stored = stored }

    public var shown: Set<KiwiHubSpacePart> {
        guard let stored else { return Self.byDefault }
        return Set(stored.compactMap(KiwiHubSpacePart.init(rawValue:)))
    }

    /// Shows exactly `parts`; the default stores nothing unless a
    /// later release's name has to stay.
    public mutating func set(_ parts: Set<KiwiHubSpacePart>) {
        let unknown = (stored ?? []).filter {
            KiwiHubSpacePart(rawValue: $0) == nil
        }
        guard parts != Self.byDefault || !unknown.isEmpty else {
            stored = nil
            return
        }
        let known = KiwiHubSpacePart.allCases.filter(parts.contains)
        stored = known.map(\.rawValue) + unknown
    }
}
