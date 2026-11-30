import Foundation

/// A stored Screen pin's target by number (#3647) at one screen
/// count (#3644): the profile's Screen `number` while `count`
/// screens are connected, or one of its areas. Stored as `"C/N"` or
/// `"C/N#<areaID>"`, which holds no `:` and so never reads as a
/// fingerprint's `name:WxH`; the runtime keys pins by fingerprint,
/// and `ScreenOrder` crosses between the two.
public struct ScreenSlotKey: Hashable, Sendable, Comparable,
    CustomStringConvertible, Codable
{
    /// How many screens the setup this number belongs to has.
    public let count: Int
    /// 1-based screen number, at most `count`.
    public let number: Int
    /// 0 for the whole screen, else an area id (#3517).
    public let areaID: Int

    /// The mark between the count and the number.
    public static let countSeparator: Character = "/"

    /// Nil for a number outside 1…`count` or a negative area id.
    public init?(count: Int, number: Int, areaID: Int = 0) {
        guard number >= 1, number <= count, areaID >= 0 else {
            return nil
        }
        self.count = count
        self.number = number
        self.areaID = areaID
    }

    /// Parses a stored key; nil for anything but `C/N` or `C/N#id`,
    /// digits only, no leading zero.
    public init?(parsing raw: String) {
        let halves = raw.split(
            separator: Self.countSeparator,
            omittingEmptySubsequences: false
        )
        guard halves.count == 2, let count = Self.digits(halves[0])
        else { return nil }
        let parts = halves[1].split(
            separator: ScreenAreaKey.separator,
            omittingEmptySubsequences: false
        )
        guard parts.count <= 2,
            let number = Self.digits(parts[0])
        else { return nil }
        var area = 0
        if parts.count == 2 {
            guard let id = Self.digits(parts[1]), id > 0 else {
                return nil
            }
            area = id
        }
        self.init(count: count, number: number, areaID: area)
    }

    /// A screen a user types (Lua, the CLI): `N` or `N#id`, the
    /// count left to the live screens. Nil for anything else, the
    /// stored `C/N` included.
    public static func typed(_ raw: String) -> (number: Int, areaID: Int)? {
        let parts = raw.split(
            separator: ScreenAreaKey.separator,
            omittingEmptySubsequences: false
        )
        guard parts.count <= 2, let number = digits(parts[0]), number >= 1
        else { return nil }
        guard parts.count == 2 else { return (number, 0) }
        guard let id = digits(parts[1]), id > 0 else { return nil }
        return (number, id)
    }

    /// `typed`'s spelling of Screen `number`, or its area: what a
    /// script names (`list_monitors`' `numbered_key`).
    public static func typedSpelling(
        _ number: Int,
        areaID: Int = 0
    ) -> String {
        areaID == 0
            ? "\(number)" : "\(number)\(ScreenAreaKey.separator)\(areaID)"
    }

    public var description: String {
        let screen = "\(count)\(Self.countSeparator)\(number)"
        return areaID == 0
            ? screen
            : "\(screen)\(ScreenAreaKey.separator)\(areaID)"
    }

    /// The same screen number, whole.
    public var screen: ScreenSlotKey {
        ScreenSlotKey(count: count, number: number)!
    }

    public static func < (a: ScreenSlotKey, b: ScreenSlotKey) -> Bool {
        (a.count, a.number, a.areaID) < (b.count, b.number, b.areaID)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let key = ScreenSlotKey(parsing: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "not a screen number: \(raw)"
            )
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }

    private static func digits(_ part: Substring) -> Int? {
        guard !part.isEmpty, part.allSatisfy({ $0.isASCII && $0.isNumber }),
            part.first != "0" || part.count == 1,
            let value = Int(part)
        else { return nil }
        return value
    }
}
