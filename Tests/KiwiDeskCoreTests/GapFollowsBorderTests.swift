import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A gap that follows the focus border's width (#4608): what it
/// resolves to, how it is stored, and that a KiwiDesk which knows
/// numbers alone still reads the file.
@Suite("Gaps follow the focus border (#4608)")
struct GapFollowsBorderTests {
    private static let both = GapSetting.Border(outer: true, inner: true)

    private func following(
        _ change: (inout BorderStyle) -> Void = { _ in }
    ) -> TilingSettings {
        var settings = TilingSettings()
        settings.gapsGlobal = .uniform(33)
        settings.gapsGlobal.border = Self.both
        change(&settings.borderStyle)
        return settings
    }

    @Test("the default border's room, one border and two")
    func defaultRoom() {
        let one = following().gaps(for: nil)
        #expect(one == .uniform(5))
        let two = following { $0.unfocusedEnabled = true }.gaps(for: nil)
        #expect(two.outer == Gaps.uniform(5).outer)
        #expect(two.inner == Gaps.uniform(10).inner)
    }

    @Test("the glow counts once, on either side")
    func glowCountsOnce() {
        let gaps = following {
            $0.width = 10
            $0.glow = true
            $0.glowSize = 6
            $0.unfocusedEnabled = true
        }.gaps(for: nil)
        #expect(gaps.outer.left == 16)
        #expect(gaps.inner.vertical == 26)
    }

    @Test("a border that is off leaves no gap, whatever it is set to")
    func borderOffIsZero() {
        let off = following {
            $0.enabled = false
            $0.unfocusedEnabled = true
            $0.glow = true
        }
        #expect(off.gaps(for: nil) == .uniform(0))
        #expect(off.borderStyle.room == 0)
    }

    @Test("each group follows on its own")
    func groupsAreApart() {
        var settings = following()
        settings.gapsGlobal.border.inner = false
        #expect(settings.gaps(for: nil).outer.top == 5)
        #expect(settings.gaps(for: nil).inner.horizontal == 33)
        settings.gapsGlobal.border = .init(inner: true)
        #expect(settings.gaps(for: nil).outer.top == 33)
        #expect(settings.gaps(for: nil).inner.horizontal == 5)
    }

    @Test("a Space's own choice outranks the general one")
    func spaceChoice() {
        var settings = following()
        settings.gapsOverride["1"] = .uniform(20)
        #expect(settings.gaps(for: "1") == .uniform(20))
        #expect(settings.gaps(for: "2") == .uniform(5))
        settings.gapsGlobal.border = .init()
        settings.gapsOverride["1"]?.border = Self.both
        #expect(settings.gaps(for: "1") == .uniform(5))
        #expect(settings.gaps(for: "2") == .uniform(33))
    }

    /// Folding a Space keeps the choice: resolved to its number, the
    /// fold would stop following the border it is read beside.
    @Test("a Space's fold keeps following")
    func foldKeepsFollowing() {
        var folded = following().resolved(for: "1")
        #expect(folded.gapsGlobal.border == Self.both)
        folded.borderStyle.width = 9
        #expect(folded.gaps(for: nil) == .uniform(9))
    }

    // MARK: - Stored form

    private func stored(_ setting: GapSetting) throws -> JSONValue {
        try #require(JSONValue(encoding: setting))
    }

    @Test(
        "the list names what follows, and is absent where nothing does",
        arguments: [
            (false, false, nil),
            (true, false, ["outer"]),
            (false, true, ["inner"]),
            (true, true, ["outer", "inner"]),
        ] as [(Bool, Bool, [String]?)]
    )
    func storedList(outer: Bool, inner: Bool, list: [String]?) throws {
        var setting = GapSetting.uniform(7)
        setting.border = .init(outer: outer, inner: inner)
        let json = try stored(setting)
        let object = try #require(json.objectValue)
        #expect(
            object["border"] == list.map { .array($0.map(JSONValue.string)) }
        )
        #expect(GapSetting.stored(json) == setting)
    }

    @Test("a word the list does not know refuses the value")
    func unknownWordIsRefused() throws {
        var object = try #require(stored(.uniform(7)).objectValue)
        object["border"] = .array([.string("top")])
        #expect(GapSetting.stored(.object(object)) == nil)
    }

    /// The gaps as KiwiDesk 6 decoded them: `Gaps` with the compiler's
    /// own decoding, inside the `gap` group. Written out here so a
    /// later change to either type cannot move it.
    private struct OldGapGroup: Decodable {
        struct Outer: Decodable {
            let top, bottom, left, right: CGFloat
        }
        struct Inner: Decodable { let horizontal, vertical: CGFloat }
        struct Gaps: Decodable {
            let outer: Outer
            let inner: Inner
        }
        struct Group: Decodable {
            let global: Gaps?
            let override: [SpaceID: Gaps]?
        }
        let gap: Group
    }

    @Test("an older KiwiDesk reads the numbers beneath")
    func olderDecoderReadsTheNumbers() throws {
        var settings = following()
        settings.gapsOverride["2"] = .uniform(12)
        settings.gapsOverride["2"]?.border = Self.both
        let data = try JSONEncoder().encode(settings)
        #expect(
            String(decoding: data, as: UTF8.self).contains("\"border\":[")
        )
        let old = try JSONDecoder().decode(OldGapGroup.self, from: data)
        #expect(old.gap.global?.outer.top == 33)
        #expect(old.gap.global?.inner.vertical == 33)
        #expect(old.gap.override?["2"]?.outer.right == 12)
    }

    @Test("settings keep the choice through their own file")
    func settingsRoundTrip() throws {
        var settings = following()
        settings.gapsOverride["2"] = .uniform(12)
        settings.gapsOverride["2"]?.border = .init(inner: true)
        let back = try JSONDecoder().decode(
            TilingSettings.self,
            from: JSONEncoder().encode(settings)
        )
        #expect(back == settings)
    }

    @Test("the card counts that read general gaps read the result")
    func columnCapReadsTheResult() {
        var numbers = TilingSettings()
        numbers.gapsGlobal = .uniform(5)
        let bounds = CGRect(x: 0, y: 0, width: 2000, height: 1000)
        #expect(
            following().scrollingColumnCap(bounds: bounds, space: nil)
                == numbers.scrollingColumnCap(bounds: bounds, space: nil)
        )
    }
}
