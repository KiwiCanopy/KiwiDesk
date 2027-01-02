import CoreGraphics
import KiwiDeskCore

/// The outer or the inner gaps, each a number or the focus border's
/// width as a whole (#4608).
enum GapGroup: CaseIterable {
    case outer
    case inner

    /// The census row of the group's "Focus border width" checkbox.
    var borderKey: SettingKey {
        switch self {
        case .outer: .gaps(.outerBorder)
        case .inner: .gaps(.innerBorder)
        }
    }

    /// The census row of the group's one slider.
    var master: SettingKey {
        switch self {
        case .outer: .gaps(.outer)
        case .inner: .gaps(.inner)
        }
    }

    @MainActor var label: String {
        switch self {
        case .outer: L("gaps.outer", "Outer gap")
        case .inner: L("gaps.inner", "Inner gap")
        }
    }

    /// The checkbox's label. Visible at rest, so it takes no search
    /// anchor (#277).
    @MainActor var borderLabel: String {
        switch self {
        case .outer: L("gaps.outer.border", "Outer gap: Focus border width")
        case .inner: L("gaps.inner.border", "Inner gap: Focus border width")
        }
    }
}

extension GapSetting {
    /// Whether `group` follows the focus border's width.
    func follows(_ group: GapGroup) -> Bool {
        switch group {
        case .outer: border.outer
        case .inner: border.inner
        }
    }

    /// Whether `group`'s stored numbers differ while it uses them: a
    /// group that follows the border has one value, whatever stands
    /// beneath it.
    func differs(_ group: GapGroup) -> Bool {
        guard !follows(group) else { return false }
        switch group {
        case .outer:
            return outer
                != Gaps.Outer(
                    top: outer.top,
                    bottom: outer.top,
                    left: outer.top,
                    right: outer.top
                )
        case .inner:
            return inner.horizontal != inner.vertical
        }
    }

    /// Sets every number of `group` to `value`.
    mutating func set(_ group: GapGroup, to value: CGFloat) {
        switch group {
        case .outer: outer = Gaps.uniform(value).outer
        case .inner: inner = Gaps.uniform(value).inner
        }
    }

    /// Checks or unchecks `group`'s "Focus border width". Unchecked,
    /// the slider starts from the value just shown, or from the number
    /// last stored while the border is off. Checked again over a
    /// `saved` choice that follows, the saved numbers return beneath,
    /// so the draft reads as unchanged.
    mutating func follow(
        _ group: GapGroup,
        _ on: Bool,
        style: BorderStyle,
        saved: GapSetting?
    ) {
        var numbers = on ? saved : nil
        if let held = saved, !held.follows(group) { numbers = nil }
        if !on, style.enabled, follows(group) {
            numbers = GapSetting(resolved(by: style))
        }
        switch group {
        case .outer:
            border.outer = on
            if let numbers { outer = numbers.outer }
        case .inner:
            border.inner = on
            if let numbers { inner = numbers.inner }
        }
    }
}

extension Gaps {
    /// The value `group`'s one slider shows.
    func shown(_ group: GapGroup) -> CGFloat {
        switch group {
        case .outer: outer.top
        case .inner: inner.horizontal
        }
    }
}
