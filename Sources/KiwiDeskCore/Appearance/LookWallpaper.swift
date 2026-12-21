import Foundation

/// The picture a look sets as the wallpaper (#3478): one for every
/// screen, or one per screen number (#3647, "numbers, not
/// hardware"). Each name is a library file, `<sha256>.<ext>`, never
/// a path. Stored under one `wallpaper` key, a string or an object
/// keyed by the number's decimal spelling. A look's own drawn
/// background (#3925) is that object with one more key, `drawn`: an
/// older build drops the key and wears the pictures as they stand.
public enum LookWallpaper: Sendable, Equatable, Codable {
    case all(String)
    case perScreen([Int: String])
    /// KiwiDesk's drawing of the shipped look `look`, at the size of
    /// each screen it was drawn for. Its keys are slots, not screen
    /// numbers: `KiwiCore.wallpaperName(_:on:)` picks by shape, so
    /// never read one by number. A screen of another shape gets
    /// its own (`KiwiCore.drawMissingScreens`).
    case drawn(look: String, [Int: String])

    /// Every library file this names: what cleanup, the sweep, a
    /// backup and an export read (#3478 ▸ the one `names` accessor).
    public var names: Set<String> {
        switch self {
        case .all(let name): [name]
        case .perScreen(let map), .drawn(_, let map): Set(map.values)
        }
    }

    /// The picture screen `number` wears: its own entry, else the
    /// lowest-numbered one; one picture covers every screen.
    public func name(forScreen number: Int) -> String? {
        switch self {
        case .all(let name):
            return name
        case .perScreen(let map), .drawn(_, let map):
            if let own = map[number] { return own }
            return map.min { $0.key < $1.key }?.value
        }
    }

    /// `map` with an entry at `last`, the lowest-numbered picture where
    /// it has none: the highest number says how many screens the
    /// pictures are for (`KiwiCore.renumbered`, #3954).
    static func filled(
        _ map: [Int: String],
        upTo last: Int?
    ) -> [Int: String] {
        guard let last, map[last] == nil,
            let lowest = map.min(by: { $0.key < $1.key })?.value
        else { return map }
        return map.merging([last: lowest]) { own, _ in own }
    }

    /// How many pictures it holds; 1 for one on every screen. Two
    /// screens of one shape share a drawing, which counts once.
    public var count: Int {
        switch self {
        case .all: 1
        case .perScreen(let map): map.count
        case .drawn: names.count
        }
    }

    /// This value fit for use: a key not `^[1-9][0-9]*$` and a name
    /// failing `isLibraryName` dropped, nil when nothing is left.
    /// Never collapses a map into `.all`.
    public var admitted: LookWallpaper? {
        switch self {
        case .all(let name):
            return Self.isLibraryName(name) ? self : nil
        case .perScreen(let map):
            let kept = Self.admitted(map)
            return kept.isEmpty ? nil : .perScreen(kept)
        case .drawn(let look, let map):
            let kept = Self.admitted(map)
            return kept.isEmpty ? nil : .drawn(look: look, kept)
        }
    }

    private static func admitted(_ map: [Int: String]) -> [Int: String] {
        map.filter { $0.key >= 1 && isLibraryName($0.value) }
    }

    /// The extensions a library picture may carry (#3478 ▸ 2026-11-24,
    /// #3699).
    public static let extensions = [
        "heic", "jpg", "jpeg", "png", "tiff", "webp",
    ]

    /// Whether `name` is `<64 lowercase hex>.<extension>`.
    public static func isLibraryName(_ name: String) -> Bool {
        let parts = name.split(
            separator: ".",
            omittingEmptySubsequences: false
        )
        guard parts.count == 2, extensions.contains(String(parts[1])),
            parts[0].count == 64
        else { return false }
        return parts[0].allSatisfy {
            ("0"..."9").contains($0) || ("a"..."f").contains($0)
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let name = try? container.decode(String.self) {
            self = .all(name)
            return
        }
        let raw = try container.decode([String: String].self)
        var map: [Int: String] = [:]
        for (key, value) in raw {
            // A key that is no screen number is dropped at
            // admission, so it decodes as no entry here.
            guard Self.isScreenKey(key), let number = Int(key) else {
                continue
            }
            map[number] = value
        }
        if let look = raw[Self.drawnKey] {
            self = .drawn(look: look, map)
        } else {
            self = .perScreen(map)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .all(let name):
            try container.encode(name)
        case .perScreen(let map):
            try container.encode(Self.keyed(map))
        case .drawn(let look, let map):
            var raw = Self.keyed(map)
            raw[Self.drawnKey] = look
            try container.encode(raw)
        }
    }

    /// The stored key naming the shipped look a picture draws. No
    /// screen number, so a build before it drops it.
    static let drawnKey = "drawn"

    /// `[Int: String]` encodes as a pair array; the stored shape is
    /// an object keyed by the number.
    private static func keyed(_ map: [Int: String]) -> [String: String] {
        Dictionary(
            uniqueKeysWithValues: map.map { (String($0.key), $0.value) }
        )
    }

    private static func isScreenKey(_ key: String) -> Bool {
        guard let first = key.first, ("1"..."9").contains(first) else {
            return false
        }
        return key.allSatisfy { ("0"..."9").contains($0) }
            && key.count <= 6
    }
}

extension LookWallpaper {
    /// Whether both hold one drawing, however many screens each has
    /// it for: a profile may lag behind the look it was picked from
    /// by the screens drawn since (#3925).
    func sharesDrawing(with other: LookWallpaper?) -> Bool {
        guard case .drawn(let look, _) = self,
            case .drawn(let theirs, _)? = other
        else { return false }
        return look == theirs && !names.isDisjoint(with: other?.names ?? [])
    }

    /// Whether this is KiwiDesk's drawing of shipped look `name`.
    func isDrawing(of name: String) -> Bool {
        if case .drawn(let look, _) = self { return look == name }
        return false
    }

    /// This drawing with `name` for screen `number`, under the first
    /// free number where that one holds another screen's picture.
    func adding(_ name: String, forScreen number: Int) -> LookWallpaper {
        guard case .drawn(let look, var map) = self else { return self }
        var key = number
        while let held = map[key], held != name { key += 1 }
        map[key] = name
        return .drawn(look: look, map)
    }
}
