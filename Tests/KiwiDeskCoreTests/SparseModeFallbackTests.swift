import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The sparse-mode fallback follows the screen (owner ruling,
/// 2026-08-11).
@Suite("Sparse preset modes follow the screen")
struct SparseModeFallbackTests {
    private let laptop = CGSize(width: 1728, height: 1117)
    private let screen27 = CGSize(width: 2560, height: 1440)

    private func display(_ size: CGSize) -> Display {
        Display(
            id: DisplayID(1),
            name: "S",
            frame: CGRect(origin: .zero, size: size)
        )
    }

    /// A sparse one-screen preset, the shape this ruling exists
    /// for: the retired Minimalist declared nothing for Space 2.
    /// The shipped family declares every Space, so the sweep takes
    /// it beside them.
    private let sparse = StandardLayout(
        name: "Sparse",
        screenCount: 1,
        spaceCount: 4,
        spaceModes: ["1": .scrolling, "3": .monocle, "4": .floating],
        spaceScreens: [:],
        isStandard: false,
        tuning: .preset(PresetTuning())
    )

    private var oneScreen: [StandardLayout] {
        StandardProfiles.workflows.filter { $0.screenCount == 1 }
            + [sparse]
    }

    @Test("a laptop never receives BSP from a sparse preset")
    func laptopNeverGetsBsp() throws {
        for layout in oneScreen {
            let composed = try #require(
                ProfileComposition.compose(
                    layout: layout,
                    displays: [display(laptop)],
                    mainID: DisplayID(1)
                )
            )
            // Unlisted spaces only: a preset that DECLARES bsp is
            // allowed to, and `declaredModesWin` requires it.
            for space in layout.plannedSpaces
            where layout.spaceModes[space] == nil {
                // `?? .bsp` deliberately: `spaceModes` is
                // `[SpaceID: LayoutMode]`, so a bare `!= .bsp`
                // over the Optional PASSES on nil — a composer
                // that wrote no mode at all left this whole suite
                // green (guard-prover, 2026-08-11). The fallback
                // makes "wrote nothing" read as the thing it
                // resolves to at every consumer anyway.
                let mode = composed.spaceModes[space] ?? .bsp
                #expect(
                    mode != .bsp,
                    Comment(
                        rawValue:
                            "\(layout.name) put BSP on a laptop "
                            + "at space \(space.raw) — the one "
                            + "layout ScreenClass rules out there"
                    )
                )
            }
        }
        // Vacuity: a sparse preset must exist, or the sweep asks
        // nothing at all.
        #expect(
            oneScreen.contains {
                $0.spaceModes.count < $0.spaceCount
            }
        )
    }

    @Test("a declared mode is never overridden by the screen")
    func declaredModesWin() throws {
        let layout = sparse
        #expect(!layout.spaceModes.isEmpty)
        for (space, mode) in layout.spaceModes {
            #expect(
                layout.mode(of: space, on: .laptop) == mode,
                "the screen overrode a declared mode"
            )
        }
    }

    /// Where the caller cannot know the hardware — a preset card
    /// drawing a three-screen plan on a one-screen Mac — the
    /// historic answer stands rather than an invented shape.
    @Test("an unknown screen keeps the historic bsp answer")
    func unknownScreenKeepsBsp() {
        let layout = StandardLayout(
            name: "T",
            screenCount: 1,
            spaceCount: 2,
            spaceModes: ["1": .grid],
            spaceScreens: [:],
            isStandard: false,
            tuning: .preset(PresetTuning())
        )
        #expect(layout.mode(of: SpaceID("2"), on: nil) == .bsp)
        #expect(
            layout.mode(of: SpaceID("2"), on: .laptop) == .scrolling
        )
        #expect(
            layout.mode(of: SpaceID("2"), on: .desktop) == .grid
        )
    }

    /// A sparse preset follows the starter's order (#1663): Stack
    /// first on both ultrawides, where it once kept Track.
    @Test("an ultrawide gives a sparse preset Stack")
    func ultrawideFollowsTheStarter() {
        let layout = StandardLayout(
            name: "T",
            screenCount: 1,
            spaceCount: 2,
            spaceModes: ["1": .grid],
            spaceScreens: [:],
            isStandard: false,
            tuning: .preset(PresetTuning())
        )
        for shape in ScreenClass.allCases {
            #expect(
                layout.mode(of: SpaceID("2"), on: shape)
                    == shape.layouts.first
            )
        }
        for shape in [ScreenClass.ultrawide, .superUltrawide] {
            #expect(layout.mode(of: SpaceID("2"), on: shape) == .stack)
        }
    }
}
