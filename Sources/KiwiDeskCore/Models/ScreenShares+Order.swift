import Foundation

/// The one crossing between `display_areas` — shares keyed by
/// screen number — and the points-per-fingerprint splits every
/// layout and Settings reader takes (#3647 ▸ lane 3). A screen
/// takes the split of the number `order` gives it, twins the lower
/// number's; a screen no number reaches draws whole.
extension Dictionary where Key == String, Value == ScreenShares {
    /// The shares Screen `number` holds at `order`'s count (#3644);
    /// nil, and a write ignored, for a number past the order.
    public subscript(
        number number: Int,
        in order: ScreenOrder
    ) -> ScreenShares? {
        get { order.key(number: number).flatMap { self[$0.description] } }
        set {
            guard let key = order.key(number: number) else { return }
            self[key.description] = newValue
        }
    }

    /// The verdict on the split the screen `fingerprint` takes under
    /// `order`, in its own points; `.whole` where it holds no number
    /// or its number holds no split.
    public func verdict(
        on fingerprint: String,
        order: ScreenOrder,
        floors: AreaFloors
    ) -> ScreenSplit.Verdict {
        guard let number = order.number(of: fingerprint),
            let size = ScreenShares.size(of: fingerprint),
            let shares = self[number: number, in: order]
        else { return .whole }
        return ScreenSplit.verdict(
            shares.resolved(width: size.width, height: size.height),
            width: size.width,
            height: size.height,
            floors: floors
        )
    }

    /// The split the screen `fingerprint` draws under `order` and
    /// `floors`; nil where it draws whole.
    public func split(
        on fingerprint: String,
        order: ScreenOrder,
        floors: AreaFloors
    ) -> ScreenSplit? {
        verdict(on: fingerprint, order: order, floors: floors).split
    }

    /// Every split `order`'s screens draw, keyed by fingerprint.
    public func splits(
        order: ScreenOrder,
        floors: AreaFloors
    ) -> [String: ScreenSplit] {
        var result: [String: ScreenSplit] = [:]
        for fingerprint in order.fingerprints
        where result[fingerprint] == nil {
            result[fingerprint] = split(
                on: fingerprint,
                order: order,
                floors: floors
            )
        }
        return result
    }

    /// Every split of `order`'s screens and of each set's own, keyed
    /// by fingerprint: a profile's draft, whose rows name screens no
    /// longer connected. `order` numbers a screen first, then each
    /// set in turn.
    public func splits(
        order: ScreenOrder,
        sets: [MonitorSet],
        floors: AreaFloors
    ) -> [String: ScreenSplit] {
        var result = splits(order: order, floors: floors)
        for set in sets {
            result.merge(splits(order: set.order, floors: floors)) {
                kept,
                _ in kept
            }
        }
        return result
    }

    /// Stores `split`, laid on the screen `fingerprint`, as the
    /// shares of the number `order` gives it; nil removes them. A
    /// screen holding no number stores nothing; false then.
    @discardableResult
    public mutating func store(
        _ split: ScreenSplit?,
        on fingerprint: String,
        order: ScreenOrder
    ) -> Bool {
        guard let number = order.number(of: fingerprint),
            let size = ScreenShares.size(of: fingerprint)
        else { return false }
        self[number: number, in: order] = split.map {
            ScreenShares(
                $0,
                width: size.width,
                height: size.height,
                keeping: self[number: number, in: order]
            )
        }
        return true
    }
}
