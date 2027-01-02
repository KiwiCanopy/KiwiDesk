import CoreGraphics
import Foundation

/// A stored gap choice (#4608): the numbers, and which of outer and
/// inner follow the focus border's width instead. Layouts never see
/// it: `TilingSettings.gaps(for:)` resolves it to plain `Gaps`.
public struct GapSetting: Sendable, Equatable {
    /// Which groups follow the border, each as a whole.
    public struct Border: Sendable, Equatable {
        public var outer: Bool
        public var inner: Bool

        public init(outer: Bool = false, inner: Bool = false) {
            self.outer = outer
            self.inner = inner
        }
    }

    /// The numbers, kept beneath a group that follows the border: an
    /// older KiwiDesk reads them, and a border switched off returns
    /// to them when the choice ends.
    public var outer: Gaps.Outer
    public var inner: Gaps.Inner
    public var border: Border

    public init(
        outer: Gaps.Outer = .init(),
        inner: Gaps.Inner = .init(),
        border: Border = .init()
    ) {
        self.outer = outer
        self.inner = inner
        self.border = border
    }

    /// Plain numbers, following nothing.
    public init(_ gaps: Gaps) {
        self.init(outer: gaps.outer, inner: gaps.inner)
    }

    /// One number for all six gaps.
    public static func uniform(_ value: CGFloat) -> GapSetting {
        GapSetting(Gaps.uniform(value))
    }

    /// The gaps in force under `style`: a following group takes the
    /// border's room, any other its own numbers.
    public func resolved(by style: BorderStyle) -> Gaps {
        let room = style.gapRoom
        return Gaps(
            outer: border.outer ? room.outer : outer,
            inner: border.inner ? room.inner : inner
        )
    }

    /// This choice with the border's room written beneath each
    /// following group, as a look stores it. Read off the border's
    /// shape alone, two borders between windows, since a look carries
    /// neither on/off switch.
    func settled(on style: BorderStyle) -> GapSetting {
        var shape = style
        shape.unfocusedEnabled = true
        let fit = shape.fittingGaps()
        var out = self
        if border.outer { out.outer = fit.outer }
        if border.inner { out.inner = fit.inner }
        return out
    }

    /// This choice with `current`'s number beneath a group both
    /// follow: a look moves no gap there, so it changes nothing and
    /// still reads as applied.
    public func keepingBeneath(_ current: GapSetting) -> GapSetting {
        var out = self
        if border.outer, current.border.outer { out.outer = current.outer }
        if border.inner, current.border.inner { out.inner = current.inner }
        return out
    }
}

extension GapSetting: Codable {
    enum CodingKeys: String, CodingKey, CaseIterable {
        case outer
        case inner
        case border
    }

    /// The words of the stored `border` list.
    enum Group: String, Codable, CaseIterable {
        case outer
        case inner
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        outer = try container.decode(Gaps.Outer.self, forKey: .outer)
        inner = try container.decode(Gaps.Inner.self, forKey: .inner)
        let groups =
            try container.decodeIfPresent([Group].self, forKey: .border)
            ?? []
        border = Border(
            outer: groups.contains(.outer),
            inner: groups.contains(.inner)
        )
    }

    /// Writes the list beside the numbers, and none while nothing
    /// follows, so a file without the choice keeps its old shape.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(outer, forKey: .outer)
        try container.encode(inner, forKey: .inner)
        var groups: [Group] = []
        if border.outer { groups.append(.outer) }
        if border.inner { groups.append(.inner) }
        if !groups.isEmpty {
            try container.encode(groups, forKey: .border)
        }
    }
}
