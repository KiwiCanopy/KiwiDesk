import Foundation
import Testing

@testable import KiwiDeskCore

/// `LookSchema` (#3892) states what an imported look may hold, so
/// each rule is held to what import does: a value is written
/// through `ShelfLook.apply(path:value:to:)`, the setters' own
/// door, and read back through `LookKeys.extract`.
@Suite("Look schema")
struct LookSchemaTests {
    @Test("every look path has exactly one rule")
    func everyPathIsRuled() {
        #expect(Set(LookSchema.rules.keys) == Set(LookKeys.all))
        #expect(LookSchema.rules.count == LookKeys.all.count)
    }

    @Test("each rule's kind is the stored value's")
    func kindsMatchTheStore() throws {
        let stored = LookKeys.extract(from: TilingSettings())
        for (path, rule) in LookSchema.rules {
            let value = try #require(stored[path], "\(path) stores nothing")
            switch (rule, value) {
            case (.bool, .bool), (.number, .number), (.font, .string),
                (.gaps, .object):
                break
            case (.choice(let cases), .string(let raw)):
                #expect(cases.contains(raw), "\(path): \(raw) not a case")
            default:
                Issue.record("\(path): \(rule) but stores \(value)")
            }
        }
    }

    @Test("every enum case is one import takes")
    func choicesAreAccepted() {
        for (path, rule) in LookSchema.rules {
            guard case .choice(let cases) = rule else { continue }
            #expect(!cases.isEmpty, "\(path) has no cases")
            for raw in cases {
                #expect(
                    Self.written(path, .string(raw)) == .string(raw),
                    "\(path) refuses \(raw)"
                )
            }
            #expect(
                Self.written(path, .string("no-such-case"))
                    == Self.written(path, nil),
                "\(path) takes an unknown case"
            )
        }
    }

    @Test("a number's ends are where import clamps it")
    func numberEndsAreTheClamps() throws {
        for (path, rule) in LookSchema.rules {
            guard case .number(let low, let high) = rule else { continue }
            let span = max(1, (high ?? 0) - (low ?? 0))
            let seed = Self.seed(low: low, high: high)
            func stored(_ value: Double) -> Double? {
                Self.number(path, value, over: seed)
            }
            if let low {
                let below = stored(low - span)
                // A floor clamps or refuses; it never lets a value under.
                #expect(below == nil || below == low, "\(path) floor")
                let at = try #require(stored(low))
                #expect(abs(at - low) < 1e-9, "\(path) refuses its floor")
            }
            if let high {
                #expect(stored(high + span) == high, "\(path) max")
                let at = try #require(stored(high))
                #expect(abs(at - high) < 1e-9, "\(path) refuses its max")
            } else {
                let far = (low ?? 0) + 10_000
                #expect(stored(far) == far, "\(path) has a max")
            }
        }
    }

    @Test("every colour path is the palette's")
    func coloursAreThePalette() throws {
        let document = LookSchema.document(version: "0.0.0")
        let colours = try #require(document["colors"] as? [String])
        let automatic = try #require(
            document["automatic_colors"] as? [String]
        )
        #expect(colours == ColorPaletteKeys.all)
        #expect(Set(automatic).isSubset(of: Set(colours)))
        for path in colours {
            #expect(
                automatic.contains(path)
                    == ColorPaletteKeys.allowsAutomatic(path)
            )
        }
    }

    /// `path`'s stored value after `value` is imported over the
    /// defaults; nil `value` reads the default.
    private static func written(
        _ path: String,
        _ value: JSONValue?
    ) -> JSONValue? {
        var settings = TilingSettings()
        if let value {
            ShelfLook.apply(path: path, value: value, to: &settings)
        }
        return LookKeys.extract(from: settings, paths: [path])[path]
    }

    /// An in-range value no end case stores, so a clamp to an end
    /// never reads as the seed left standing.
    private static func seed(low: Double?, high: Double?) -> Double {
        let floor = low ?? (high ?? 2) - 2
        guard let high else { return floor + 1 }
        return (floor + high) / 2
    }

    /// The number `path` stores after importing `value` over `seed`,
    /// or nil when import left the seed standing (a refusal).
    private static func number(
        _ path: String,
        _ value: Double,
        over seed: Double
    ) -> Double? {
        var settings = TilingSettings()
        ShelfLook.apply(path: path, value: .number(seed), to: &settings)
        let before = LookKeys.extract(from: settings, paths: [path])[path]
        ShelfLook.apply(path: path, value: .number(value), to: &settings)
        let after = LookKeys.extract(from: settings, paths: [path])[path]
        if after == before, before?.numberValue != value {
            return nil
        }
        return after?.numberValue
    }
}
