import CoreGraphics
import Foundation
import KiwiDeskCore

/// Instance representing expanded row in Screens census (#678).
enum ScreensRowInstance: Hashable {
    case space(String)
    case orphan(String)
    case display(String)
    case banner
}

/// Space pinned to a screen currently disconnected.
struct OrphanPin: Identifiable, Hashable {
    let space: SpaceID
    let fingerprint: String
    /// The screen number it waits for, where the pin is one (#3647).
    var number: Int?

    var id: String { space.raw }
}

/// Expands Screens census keys into rendered instances (#678).
/// The views build one and READ it, never re-derive beside it —
/// `ScreensGateWiringTests` pins each call site — and the switch
/// is exhaustive so a new census key fails to compile until given
/// an expansion.
struct ScreensFamilyRows {
    let spaces: [SpaceID]
    /// From the model's one `resolutions()` pass — the runtime's
    /// own precedence, never re-implemented here.
    let resolutions: [SpaceID: SpaceResolution]
    let pins: [SpaceID: String]
    let displays: [Display]
    /// The draft's splits by fingerprint (#3517); a screen with
    /// none, or a whole one, is one area 0.
    var splits: [String: ScreenSplit] = [:]
    /// Stored pins to a number no connected screen holds (#3647):
    /// they wait, as a pin to a gone screen does.
    var waiting: [SpaceID: Int] = [:]

    /// Connected screens in left-to-right desk reading order.
    var orderedDisplays: [Display] {
        DeskOrder.reading(displays)
    }

    /// Whether connected screens share identical model and resolution
    /// fingerprint.
    var hasAmbiguousDisplays: Bool {
        Set(displays.map(\.fingerprint)).count < displays.count
    }

    /// The Space chips an area's body draws: those pinned to it,
    /// and on a one-screen desk, which draws no strip, the unpinned
    /// Spaces in its screen's first area (#3805).
    func chips(on key: String) -> [SpaceAssignment] {
        let area = ScreenAreaKey(parsing: key)
        let unpinnedHere = !showsStrip && area.areaID == 0
        return spaces.compactMap { space in
            // A waiting pin has its own row, never a chip (#3647).
            guard waiting[space] == nil else { return nil }
            switch resolutions[space] {
            case .pinned(let pinned) where pinned == key:
                return SpaceAssignment(space: space, kind: .pinned)
            case .main where unpinnedHere:
                return SpaceAssignment(space: space, kind: .unpinned)
            default:
                return nil
            }
        }
    }

    /// Whether the main card draws the Follows main strip: on a desk
    /// of two or more screens, where following main is a choice.
    var showsStrip: Bool { displays.count > 1 }

    /// The Spaces no pin places, which follow the main screen
    /// (#3805), drawn in the strip while it shows.
    var followingMain: [SpaceID] {
        spaces.filter {
            waiting[$0] == nil && resolutions[$0] == .main
        }
    }

    /// Spaces an area holds — `key` names it as a pin stores it —
    /// with the Spaces following main where it is the first area of
    /// the main screen (#3517 ruling 29).
    func held(on key: String, isMain: Bool) -> Int {
        let first = ScreenAreaKey(parsing: key).areaID == 0
        return chips(on: key).count
            + (isMain && first && showsStrip ? followingMain.count : 0)
    }

    /// `display`'s areas in reading order, each with the key a pin
    /// stores; a whole screen is one area under its fingerprint.
    func areas(of display: Display) -> [(area: ScreenArea, key: String)] {
        Self.areas(of: display, in: splits)
    }

    /// `areas(of:)` over a draft's splits, without a rows pass.
    static func areas(
        of display: Display,
        in splits: [String: ScreenSplit]
    ) -> [(area: ScreenArea, key: String)] {
        guard
            let split = ScreenSplit.effective(
                splits[display.fingerprint],
                for: display
            )
        else {
            let whole = ScreenSplit.whole(of: display).areas[0]
            return [(whole, display.fingerprint)]
        }
        return ScreenArea.readingOrder(split.areas).map { area in
            (
                area,
                ScreenAreaKey(
                    fingerprint: display.fingerprint,
                    areaID: area.id
                ).description
            )
        }
    }

    /// Stored pins for currently disconnected screens — read from
    /// the SAVED pins (a resolution can only name a connected
    /// screen), keeping the user's intent visible and clearable.
    var orphans: [OrphanPin] {
        let connected = Set(displays.map(\.fingerprint))
        let gone =
            pins
            .filter {
                !connected.contains(
                    ScreenAreaKey(parsing: $0.value).fingerprint
                )
            }
            .map { OrphanPin(space: $0.key, fingerprint: $0.value) }
        let numbered = waiting.map {
            OrphanPin(space: $0.key, fingerprint: "", number: $0.value)
        }
        return (gone + numbered).sorted { $0.space.raw < $1.space.raw }
    }

    /// Deduplicated spaces assigned to screen cards: fingerprint
    /// twins would each claim the same chips, double-counting the
    /// census expansion — the picture may draw both, the COUNT
    /// must not (code review, 2026-08-04).
    var cardedSpaces: [SpaceAssignment] {
        var seen: Set<SpaceID> = []
        return
            orderedDisplays
            .flatMap { areas(of: $0).flatMap { chips(on: $0.key) } }
            .filter { seen.insert($0.space).inserted }
    }

    func rows(for key: SettingKey) -> [ScreensRowInstance]? {
        guard case .screens(let family) = key else { return nil }
        return rows(for: family)
    }

    private func rows(
        for family: ScreensKey
    ) -> [ScreensRowInstance]? {
        switch family {
        case .spacePins:
            return cardedSpaces.map {
                ScreensRowInstance.space($0.space.raw)
            }
        case .followsMain:
            return (showsStrip ? followingMain : []).map {
                ScreensRowInstance.space($0.raw)
            }
        case .orphanPinClear:
            return orphans.map {
                ScreensRowInstance.orphan($0.space.raw)
            }
        case .fingerprints, .displayAreas, .screenNumbers:
            return orderedDisplays.map {
                ScreensRowInstance.display($0.fingerprint)
            }
        case .placementUnavailable, .defaultProfile:
            // Exactly one row, always — on-screen is the GATE's
            // answer, not this seam's; the default row is one row
            // for the connected count (#3648).
            return [.banner]
        }
    }
}
