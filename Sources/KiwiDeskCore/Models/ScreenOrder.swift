import CoreGraphics
import Foundation

/// Which physical screen holds which number (#3647): Screen k is
/// `fingerprints[k - 1]`, and every connected screen holds one
/// (#3647 ▸ always-numbered ruling). The one crossing between the
/// stored, number-keyed pins and the runtime's fingerprint-keyed
/// ones; a reader takes `KiwiCore.liveScreenOrder`, never an order
/// of its own, and a number a user types or reads takes
/// `KiwiCore.numberedScreens`.
public struct ScreenOrder: Equatable, Sendable {
    public let fingerprints: [String]

    public init(_ fingerprints: [String]) {
        self.fingerprints = fingerprints
    }

    /// The suggested numbering: left to right, ties top to bottom
    /// (AppKit frames, so a higher screen has the larger `maxY`).
    public static func leftToRight(_ displays: [Display]) -> ScreenOrder {
        ScreenOrder(displays.sorted(by: precedes).map(\.fingerprint))
    }

    /// The numbering that keeps a known setup's numbers (#3648 ▸
    /// known-screens and Sitting A rulings), read from `sets` alone:
    /// with more screens than a set, the first set whose every
    /// screen is connected keeps its order and the other `displays`
    /// take the next numbers; with as many, the set sharing the most
    /// connected screens (the first stored on a tie) keeps their
    /// numbers and each new screen takes a free one. New screens go
    /// left to right, ties top to bottom, and a twin past a set's
    /// copies is new. With fewer screens than every set and no set
    /// of their count, `shrinking`'s order (#3644). Nil where no set
    /// qualifies, or one covers the screens (`order(matching:)`'s
    /// case).
    public static func continuing(
        _ sets: [MonitorSet],
        displays: [Display]
    ) -> ScreenOrder? {
        let sorted = displays.sorted(by: precedes)
        for set in sets
        where !set.monitors.isEmpty && set.monitors.count < sorted.count {
            let (known, rest) = knownSlots(set, among: sorted)
            if known.count == set.monitors.count {
                return ScreenOrder(set.monitors + rest.map(\.fingerprint))
            }
        }
        var best: (shared: Int, order: ScreenOrder)?
        for set in sets where set.monitors.count == sorted.count {
            let (known, rest) = knownSlots(set, among: sorted)
            guard !known.isEmpty, known.count < sorted.count,
                known.count > best?.shared ?? 0
            else { continue }
            var newcomers = rest.map(\.fingerprint).makeIterator()
            let order = set.monitors.indices.map { slot in
                known.contains(slot)
                    ? set.monitors[slot]
                    : newcomers.next() ?? set.monitors[slot]
            }
            best = (known.count, ScreenOrder(order))
        }
        if let order = best?.order { return order }
        guard !sets.contains(where: { $0.monitors.count == sorted.count })
        else { return nil }
        return shrinking(sets, sorted: sorted)
    }

    /// The slots of `set` a connected screen holds, each screen
    /// taken once in stored order, and the screens left over.
    static func knownSlots(
        _ set: MonitorSet,
        among sorted: [Display]
    ) -> (slots: Set<Int>, rest: [Display]) {
        var rest = sorted
        var slots: Set<Int> = []
        for (slot, fingerprint) in set.monitors.enumerated() {
            guard
                let at = rest.firstIndex(where: {
                    $0.fingerprint == fingerprint
                })
            else { continue }
            rest.remove(at: at)
            slots.insert(slot)
        }
        return (slots, rest)
    }

    /// Whether `a` comes before `b` left to right, ties top to
    /// bottom: the one geometric order numbers are suggested and
    /// twins told apart in.
    public static func precedes(_ a: Display, _ b: Display) -> Bool {
        if a.frame.minX != b.frame.minX {
            return a.frame.minX < b.frame.minX
        }
        return a.frame.maxY > b.frame.maxY
    }

    /// The runtime key `slot` names, nil for a number past the order.
    public func runtimeKey(of slot: ScreenSlotKey) -> ScreenAreaKey? {
        guard holds(slot) else { return nil }
        return ScreenAreaKey(
            fingerprint: fingerprints[slot.number - 1],
            areaID: slot.areaID
        )
    }

    /// The number a runtime key's screen holds, through
    /// `number(of:)`: the lower numbered one for twins, which the
    /// runtime cannot tell apart. Nil for a screen outside the order.
    public func slot(of key: ScreenAreaKey) -> ScreenSlotKey? {
        number(of: key.fingerprint).flatMap {
            self.key(number: $0, areaID: key.areaID)
        }
    }

    /// How many screens this order numbers: the count every number
    /// it reads or writes belongs to (#3644).
    public var count: Int { fingerprints.count }

    /// Screen `number` at this order's count, or one of its areas;
    /// nil for a number past the order.
    public func key(number: Int, areaID: Int = 0) -> ScreenSlotKey? {
        ScreenSlotKey(count: count, number: number, areaID: areaID)
    }

    /// The key a number a user types stores under (#3644): this
    /// count's where the order holds it, else the setup of exactly
    /// `number` screens, the first that has it — so a value written
    /// for a screen not connected waits for it.
    public func storedKey(number: Int, areaID: Int = 0) -> ScreenSlotKey? {
        key(number: number, areaID: areaID)
            ?? ScreenSlotKey(count: number, number: number, areaID: areaID)
    }

    /// A typed `N` or `N#id` (Lua, the CLI) as a stored key through
    /// `storedKey(number:areaID:)`; nil for anything else.
    public func storedKey(typed raw: String) -> ScreenSlotKey? {
        ScreenSlotKey.typed(raw).flatMap {
            storedKey(number: $0.number, areaID: $0.areaID)
        }
    }

    /// Whether a screen of this order holds `slot`'s number: one of
    /// this order's count (#3644). A stored number it does not hold —
    /// another count's, or one past the order — waits, and a write
    /// keeps it.
    public func holds(_ slot: ScreenSlotKey) -> Bool {
        slot.count == count && slot.number <= count
    }

    /// Whether `raw`, a stored `C/N` or `C/N#id` key, names a
    /// screen of this order; false for anything else.
    public func holds(raw: String) -> Bool {
        ScreenSlotKey(parsing: raw).map(holds) ?? false
    }

    /// The number `fingerprint` answers to: the lower one for twins,
    /// which the runtime cannot tell apart; nil past the order.
    public func number(of fingerprint: String) -> Int? {
        numbers(of: fingerprint).first
    }

    /// Every number `fingerprint` holds (two for twins).
    public func numbers(of fingerprint: String) -> [Int] {
        fingerprints.indices
            .filter { fingerprints[$0] == fingerprint }
            .map { $0 + 1 }
    }

    /// Stored pins as the runtime keys them; a number this order does
    /// not hold — another count's, or past the order — is left out.
    public func runtime(
        _ stored: [SpaceID: ScreenSlotKey]
    ) -> [SpaceID: String] {
        stored.compactMapValues { runtimeKey(of: $0)?.description }
    }

    /// Runtime pins as stored. A pin to a screen outside the order
    /// is dropped; a Space it does not pin keeps a stored number this
    /// order does not hold — another count's (#3644), its screen not
    /// connected, or a hand edit (#3647 ▸ no-fit ruling) — and a pin
    /// it writes replaces only this count's.
    public func storing(
        runtime: [SpaceID: String],
        over stored: [SpaceID: ScreenSlotKey]
    ) -> [SpaceID: ScreenSlotKey] {
        var result = stored.filter { !holds($0.value) }
        for (space, pin) in runtime {
            if let slot = slot(of: ScreenAreaKey(parsing: pin)) {
                result[space] = slot
            }
        }
        return result
    }

    /// A profile's pins at this order's count — the one view of
    /// them a draft, a live seed or an apply reads (#3644).
    public func view(of pins: ScreenPins) -> [SpaceID: ScreenSlotKey] {
        pins.view(count: count)
    }

    /// A profile's pins as the runtime keys them on these screens:
    /// this count's alone.
    public func runtime(_ pins: ScreenPins) -> [SpaceID: String] {
        runtime(view(of: pins))
    }

    /// `view`, numbers of this order, as this count's pins of
    /// `stored`: every other count's stay as stored (#3644 ▸
    /// "count-1 edits never touch count-2 pins"). The one merge a
    /// write of a profile's pins takes.
    public func storing(
        view: [SpaceID: ScreenSlotKey],
        over stored: ScreenPins
    ) -> ScreenPins {
        var result = stored
        result.replace(count: count, with: view.filter { holds($0.value) })
        return result
    }

    /// Runtime pins as this count's pins of `stored`, every other
    /// count's kept.
    public func storing(
        runtime: [SpaceID: String],
        over stored: ScreenPins
    ) -> ScreenPins {
        storing(view: storing(runtime: runtime, over: [:]), over: stored)
    }

    /// This order with Screen `number` given to `fingerprint`, the
    /// screen holding it before taking `fingerprint`'s old number —
    /// a swap. Nil for a number past the order or a screen outside
    /// it.
    public func renumbering(
        _ fingerprint: String,
        to number: Int
    ) -> ScreenOrder? {
        guard number >= 1, number <= fingerprints.count,
            let from = fingerprints.firstIndex(of: fingerprint)
        else { return nil }
        var result = fingerprints
        result.swapAt(from, number - 1)
        return ScreenOrder(result)
    }
}

/// A session renumber with the profile it is for (#3647 ▸ lane 2b).
struct SessionScreenOrder: Equatable {
    var profile: String?
    var order: ScreenOrder
}
